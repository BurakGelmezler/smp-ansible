# UAT K8s Cluster — Full Wipe + Reinstall Runbook

**Audience:** UAT cluster operator (sıfırdan temiz kurulum gerektiğinde).
**Scope:** K8s cluster (6 VM 10.111.109.11–16) + Vault + ArgoCD + 18 Argo apps.
**NOT:** Data layer VM'leri (10.111.109.18+) DOKUNULMAZ; PG/Mongo/RMQ/Redis/etc state korunur.

> **Not:** Bu runbook 2026-05-04'te ilk uygulamadan derlendi. Sıkça karşılaşılan
> hatalar [hatalar_cozumler.md](../../../hatalar_cozumler.md) içinde.

---

## Önkoşullar

| # | Ne | Nerede |
|---|------|--------|
| 1 | Mac üzerinde ansible 8.7.x + collections (community.general, ansible.posix, kubernetes.core) | operator workstation |
| 2 | `~/.ssh/uat-thor` (private key) | operator + master |
| 3 | `~/.config/ansible/uat-vault-pass` | operator |
| 4 | `customers/uat/group_vars/all/vault.yml` ansible-vault encrypted (root token + unseal keys + AppRole + GitLab token) | git |
| 5 | smp-helm repo + `argo-cd/charts/argo-cd-9.5.4.tgz` + `longhorn-system/charts/longhorn-1.11.1.tgz` + `vault/charts/vault-0.32.0.tgz` | git |

> **Operator Mac yerine alternatif:** master node'da pip ile ansible kur
> (`pip3 install ansible` + collections). Workaround sadece Mac erişimi
> yoksa kullanılır; canonical workflow Mac'ten ansible çalıştırmak.

---

## Tier akışı

```
[0] Pre-flight backup (Vault Raft snapshot — KRİTİK)
 │
 ▼
[1] RKE2 uninstall + cleanup (6 node)
 │
 ▼
[2] Tier 1: ansible kubernetes.yml (RKE2 + Cilium + kube-vip + Longhorn 1.11.1 + ingress-nginx)
 │
 ▼
[3] Vault helm install + Raft snapshot RESTORE + unseal (3 pod)
 │
 ▼
[4] ArgoCD helm install + repo secret + gitlab-imagepull (smp-* + cattle-system) + 18 app apply
 │
 ▼
[5] Smoke test (nodes, longhorn, vault, argo apps, prom targets)
```

**Toplam tahmini süre:** 60–90 dk net iş + reconcile bekleme 30 dk = **1.5–2 saat**.

---

## Adım 0 — Pre-flight Backup

### 0.1 Vault Raft snapshot (KRİTİK — secret'lar buradan kurtarılır)

`vault_root_token` `customers/uat/group_vars/all/vault.yml::vault_root_token` (encrypted).

Vault **leader pod**'dan snapshot al (vault-0 follower olabilir, leader genelde vault-1; `vault operator raft list-peers` ile kontrol):

```bash
# Operator Mac (kubectl + uat kubeconfig)
TOKEN=$(ansible-vault view customers/uat/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/uat-vault-pass | \
  grep '^vault_root_token' | cut -d'"' -f2)

# Leader pod tespiti (vault-1 olabilir)
LEADER=$(kubectl -n smp-secret exec vault-0 -c vault -- \
  sh -c "VAULT_TOKEN=$TOKEN vault operator raft list-peers" \
  | awk '/leader/ {print $1}')
echo "Vault leader: $LEADER"

# Snapshot leader'dan
kubectl -n smp-secret exec $LEADER -c vault -- \
  sh -c "VAULT_TOKEN=$TOKEN vault operator raft snapshot save /tmp/uat-vault-pre-wipe.snap"

# Lokal'e kopya (KALICI YEDEK)
kubectl -n smp-secret cp $LEADER:/tmp/uat-vault-pre-wipe.snap \
  ./uat-vault-pre-wipe.snap -c vault
sha256sum ./uat-vault-pre-wipe.snap
ls -la ./uat-vault-pre-wipe.snap   # ~900KB beklenir
```

⚠️ **`unable to read SHA256SUMS.sealed file`** hatası alırsan: snapshot **leader olmayan** pod'dan alınmaya çalışılıyordur. `list-peers` ile leader bul.

### 0.2 ArgoCD freeze (opsiyonel — wipe sırasında reconcile race önler)

Mevcut UAT zaten yıkılacaksa gereksiz. Ama snapshot sonrası Argo bir şey reconcile etmesin diye:

```bash
kubectl -n smp-delivery scale deploy argocd-application-controller --replicas=0
kubectl -n smp-delivery scale sts argocd-application-controller --replicas=0 2>/dev/null
```

---

## Adım 1 — RKE2 uninstall (6 UAT node)

`/usr/local/bin/rke2-uninstall.sh` mevcutsa onu kullan, yoksa manuel cleanup:

```bash
for ip in 10.111.109.{11..16}; do
  echo "=== $ip ==="
  ssh -i ~/.ssh/uat-thor thor@$ip 'sudo bash -c "
    if [ -f /usr/local/bin/rke2-uninstall.sh ]; then
      /usr/local/bin/rke2-uninstall.sh
    fi
    systemctl stop rke2-server rke2-agent containerd 2>/dev/null
    systemctl disable rke2-server rke2-agent 2>/dev/null
    pkill -9 rke2 containerd kubelet 2>/dev/null
    rm -rf /usr/local/bin/rke2* /usr/local/bin/kubectl /usr/local/bin/crictl /usr/local/bin/ctr
    rm -rf /etc/systemd/system/rke2-* /etc/rancher /etc/cni /opt/cni
    rm -rf /var/lib/rancher /var/lib/kubelet /var/lib/cni /var/lib/calico
    rm -rf /run/k3s /run/calico /run/flannel /run/containerd
    rm -rf /mnt/data/rancher /mnt/data/longhorn
    systemctl daemon-reload
  "'
done
```

### Verify (her node temiz olmalı)

```bash
for ip in 10.111.109.{11..16}; do
  printf "%s: rke2_proc=%s rancher_dir=%s\n" "$ip" \
    "$(ssh -i ~/.ssh/uat-thor thor@$ip 'pgrep -c rke2 2>/dev/null || echo 0')" \
    "$(ssh -i ~/.ssh/uat-thor thor@$ip 'ls /etc/rancher 2>/dev/null | wc -l')"
done
# Beklenen: rke2_proc=0 rancher_dir=0 her satırda
```

---

## Adım 2 — Tier 1: ansible kubernetes.yml

```bash
cd ~/repos/smp-ansible   # veya Mac path
export GITLAB_DEPLOY_TOKEN="glpat-..."

# UAT inventory `firewall_enabled: true` ama K8s nodes'larda firewalld masked
# → -e ile override (UAT için kalıcı: customers/uat/group_vars/all/main.yml'a
#   `firewall_enabled: false` ekle)
ansible-playbook -i customers/uat/k8s.yml playbooks/kubernetes.yml \
  --vault-password-file ~/.config/ansible/uat-vault-pass \
  -e firewall_enabled=false
```

**Süre:** 15–30 dk.

**Phase'ler (kubernetes role):**
1. common (DNS, timezone, SELinux permissive, packages, sysctl, ulimits, firewall)
2. cert opt-in (Vault PKI yoksa skip)
3. RKE2 master-first bootstrap → kube-vip static pod (3 master HA) → join
4. Cilium (CNI) helm install
5. ingress-nginx (RKE2 bundled)
6. Hubble (UI NodePort 31235)
7. Longhorn 1.11.1 (chart bundle smp-helm/longhorn-system/charts/)

### Verify

```bash
# Master 1'den
ssh thor@10.111.109.11 "sudo /var/lib/rancher/rke2/bin/kubectl \
  --kubeconfig=/etc/rancher/rke2/rke2.yaml get nodes"
# Beklenen: 3 master + 3 worker, hepsi Ready

# Longhorn manager
ssh thor@10.111.109.11 "sudo /var/lib/rancher/rke2/bin/kubectl \
  --kubeconfig=/etc/rancher/rke2/rke2.yaml -n longhorn-system get pods | grep manager"
# Beklenen: 3/3 Running, hepsi 2/2 Ready

# Vault namespace henüz yok — Adım 3'te
```

### Yaygın hatalar

- **`module 'community.general.timezone' not found`** → master'da pip3 install ansible-core eksik; `pip3 install ansible` (full package) ile tüm collections gelir.
- **`Unit file firewalld.service is masked`** → `-e firewall_enabled=false` (UAT K8s VM'leri firewall kullanmaz, masked durumda).
- **`/root/.ssh/uat-thor: No such file or directory`** → master üzerinden ansible çalıştırıyorsan key'i `/root/.ssh/uat-thor`'a kopyala.

---

## Adım 3 — Vault helm install + Raft restore + unseal

```bash
KC="kubectl --kubeconfig=/etc/rancher/rke2/rke2.yaml"
HELM="helm --kubeconfig=/etc/rancher/rke2/rke2.yaml"
REPO=~/repos/smp-helm

# 3.1 Helm install vault
$HELM upgrade --install vault $REPO/vault \
  -n smp-secret --create-namespace \
  -f $REPO/customers/uat/values/vault.yaml \
  --wait --timeout 5m

# 3.2 vault-0 ready bekle (sealed)
$KC -n smp-secret wait --for=jsonpath='{.status.phase}'=Running pod/vault-0 --timeout=180s

# 3.3 Geçici init (1/1 Shamir — restore sonrası ESKİ keys aktif olacak)
$KC -n smp-secret exec vault-0 -c vault -- \
  vault operator init -key-shares=1 -key-threshold=1 -format=json > /tmp/temp-init.json
TEMP_KEY=$(jq -r '.unseal_keys_b64[0]' /tmp/temp-init.json)
TEMP_TOKEN=$(jq -r '.root_token' /tmp/temp-init.json)

# 3.4 Geçici unseal
$KC -n smp-secret exec vault-0 -c vault -- vault operator unseal "$TEMP_KEY"

# 3.5 Snapshot kopya + restore
$KC -n smp-secret cp ./uat-vault-pre-wipe.snap \
  vault-0:/tmp/restore.snap -c vault
$KC -n smp-secret exec vault-0 -c vault -- \
  sh -c "VAULT_TOKEN=$TEMP_TOKEN vault operator raft snapshot restore -force /tmp/restore.snap"

# 3.6 ESKİ unseal keys ile unseal (3 anahtar yeterli — 5/3 Shamir)
# Anahtarlar customers/uat/group_vars/all/vault.yml::vault_unseal_keys[0..2]
for KEY in \
  "FHrmO9erhl8Xl8/ehpfNdtjkJQkKQPO9lwqfYDLKcYsU" \
  "zBTb363CCjJA4Rqc5vb8T+enZmFbHxrCfd+d/kuUv7mH" \
  "igPUAUCgsEh5yGVpcfCJ16ZfUtP28vAUR1Yk2GgLnLJ5"; do
  $KC -n smp-secret exec vault-0 -c vault -- vault operator unseal "$KEY"
done

# 3.7 vault-1, vault-2 raft join + unseal (otomatik join service DNS'inden)
sleep 15
for pod in vault-1 vault-2; do
  $KC -n smp-secret wait --for=jsonpath='{.status.phase}'=Running pod/$pod --timeout=120s
  for KEY in \
    "FHrmO9erhl8Xl8/ehpfNdtjkJQkKQPO9lwqfYDLKcYsU" \
    "zBTb363CCjJA4Rqc5vb8T+enZmFbHxrCfd+d/kuUv7mH" \
    "igPUAUCgsEh5yGVpcfCJ16ZfUtP28vAUR1Yk2GgLnLJ5"; do
    $KC -n smp-secret exec $pod -c vault -- vault operator unseal "$KEY"
  done
done

# 3.8 Verify — tüm 3 pod sealed=false, ESKİ root token çalışıyor
$KC -n smp-secret exec vault-0 -c vault -- vault status | grep -E "Sealed|HA"
$KC -n smp-secret exec vault-0 -c vault -- \
  sh -c "VAULT_TOKEN=hvs.Lnnf8hC0BI9Z4E1c8SO793Ak vault kv list smp/"
# Beklenen: smp/admin_ui/, smp/data_layer/, smp/certificates/, ... (eski içerik)
```

⚠️ **`vault_unseal_keys` placeholder**: Yukarıdaki 3 key UAT'a özel. **Restore'dan sonra ESKİ Vault'un unseal keys'i geçerli** (snapshot Raft state'i + master key'i içerir).

---

## Adım 4 — ArgoCD helm install + apps apply

```bash
KC="kubectl --kubeconfig=/etc/rancher/rke2/rke2.yaml"
HELM="helm --kubeconfig=/etc/rancher/rke2/rke2.yaml"
REPO=~/repos/smp-helm

# 4.1 Helm install argocd (umbrella chart 9.5.4)
$HELM upgrade --install argocd $REPO/argo-cd \
  -n smp-delivery --create-namespace \
  -f $REPO/argo-cd/values.yaml \
  -f $REPO/argo-cd/values-uat.yaml \
  --wait --timeout 5m

# 4.2 Repo secret (smp-helm GitLab auth)
$KC apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: repo-smp-helm
  namespace: smp-delivery
  labels:
    argocd.argoproj.io/secret-type: repository
stringData:
  type: git
  url: https://gitlab.com/smartmessage/devops-team/smp-helm.git
  username: oauth2
  password: glpat-7SYMLOqObCzEerG47uE1sWM6MQpvOjEKdTpnaDVidg8.01.170ej4su7
EOF

# 4.3 gitlab-imagepull her smp-* + cattle-system + longhorn-system'a
DOCKER_AUTH=$(echo -n 'oauth2:glpat-...' | base64 -w0)
DOCKER_CONFIG=$(echo "{\"auths\":{\"registry.gitlab.com\":{\"username\":\"oauth2\",\"password\":\"glpat-...\",\"auth\":\"$DOCKER_AUTH\"}}}" | base64 -w0)
for ns in smp-api smp-router smp-worker smp-ui smp-delivery smp-ingress \
          smp-observability smp-secret smp-sre cattle-system longhorn-system; do
  $KC create namespace $ns 2>/dev/null || true
  $KC -n $ns apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: gitlab-imagepull
  namespace: $ns
type: kubernetes.io/dockerconfigjson
data:
  .dockerconfigjson: $DOCKER_CONFIG
EOF
  $KC -n $ns patch sa default -p '{"imagePullSecrets":[{"name":"gitlab-imagepull"}]}' 2>/dev/null || true
done

# 4.4 Apply 18 Argo apps (app-of-apps + 17 child)
$KC apply -f $REPO/customers/uat/smp-delivery/

# 4.5 Bekle (5–15 dk)
sleep 60
$KC -n smp-delivery get applications.argoproj.io
```

---

## Adım 5 — Smoke test

```bash
KC="kubectl --kubeconfig=/etc/rancher/rke2/rke2.yaml"

echo "=== Nodes ==="
$KC get nodes -o wide

echo "=== Pod health (unhealthy expected: 0–5) ==="
$KC get pods -A | awk '$4!="Running" && $4!="Completed"' | wc -l

echo "=== Vault ==="
$KC -n smp-secret exec vault-0 -c vault -- vault status | grep -E "Sealed|HA Enabled"

echo "=== Longhorn manager 5/5 ==="
$KC -n longhorn-system get pods -l app=longhorn-manager

echo "=== Argo apps Synced/Healthy ==="
$KC -n smp-delivery get applications.argoproj.io \
  -o custom-columns=NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status

echo "=== Prometheus targets UP/DOWN ==="
PPOD=$($KC -n smp-observability get pods --no-headers | grep prometheus-prometheus-0 | awk '{print $1}')
$KC -n smp-observability exec $PPOD -c prometheus -- \
  wget -qO- http://localhost:9090/api/v1/targets | \
  grep -oE '"health":"[a-z]+"' | sort | uniq -c
```

---

## Rollback

Tier 1 fail olursa:
- `--atomic` flag eklemedik bilerek (ansible role'leri idempotent, partial fail rerun ile düzeltilebilir).
- Hata fixle, aynı `ansible-playbook` komutunu tekrarla.

Vault restore fail olursa:
- `helm uninstall vault -n smp-secret` + ns delete + `helm install` baştan + restore tekrar.
- Snapshot her zaman lokal'de kalır (silmeden önce işin bittiğine emin ol).

ArgoCD apps fail olursa:
- Argo app'leri tek tek `kubectl apply` ile ekle, hata loglarına bak.
- Repo secret eksikse `Unknown` status; gitlab-imagepull eksikse pod'lar `ImagePullBackOff`.

---

## Bilinen blocker — sabah debug

### Attempt #5 (2026-05-04 07:06) — `Run RKE2 install` sessizce fail

Tüm 6 node'da:
- Ansible task `kubernetes : Run RKE2 install (server)` 14s sürdü, return 0
- AMA `/usr/local/bin/rke2` **kurulmadı** + `rke2-server.service` systemd unit YOK
- Sonraki task `Enable and start rke2-server` fatal: `Could not find the requested service rke2-server: host`

**Olası root cause** (debug için):
- RKE2 install script (`https://get.rke2.io` veya internal mirror) çalıştı ama binary copy / systemd unit yaratma adımı sessizce fail oldu (return 0).
- `INSTALL_RKE2_VERSION`, `INSTALL_RKE2_TYPE`, `INSTALL_RKE2_ARTIFACT_PATH` env var'ları eksik / yanlış olabilir.
- `use_internal_mirror: true` ile platform-artifacts'tan tarball çekme: `Download RKE2 airgap images tarball` task fatal verdi (3 master, run sırasında log'da görüldü) ama install task yine de "ok" geçti.

**Sabah debug komutları:**
```bash
# Node'da manuel çalıştır + log al
ssh thor@10.111.109.11 "sudo bash -x /tmp/rke2-install.sh 2>&1 | tee /tmp/rke2-install-debug.log"

# veya ansible -vvv ile
ansible-playbook -vvv -i customers/uat/k8s.yml playbooks/kubernetes.yml \
  --tags rke2 --limit kube_master[0] \
  -e firewall_enabled=false
```

**Geçici workaround** (sabah denenecek):
- `roles/kubernetes/tasks/install.yml` içinde `Run RKE2 install` task'a `register: rke2_install` + `failed_when: rke2_install.rc != 0` ekle (sessiz fail'i yakalar).
- Veya manuel bir master'a curl ile install + diğerleri join.

### Şu anki cluster state (sabah uyandığında)

- 6 node temiz wipe + reboot edilmiş (rke2_proc=0, /etc/rancher boş, /usr/local/bin/rke2 yok)
- `/opt/wipe/` master 1 (10.111.109.11) altında: `smp-ansible/`, `smp-helm/`, `uat-vault-pre-wipe.snap` (902KB), `uat-vault-pass`, `vault-restore.sh`, `argocd-bootstrap.sh`, `tier1.log` (5 attempt log'u dahil)
- Vault snapshot 3 yedek (Windows Documents + Windows tmp + master /opt/wipe)
- Vault root token + 5 unseal key `customers/uat/group_vars/all/vault.yml` encrypted

## Change Log

| Tarih | Değişiklik |
|-------|------------|
| 2026-05-04 | İlk sürüm — UAT wipe + reinstall ilk uygulamadan derlendi. |
| 2026-05-04 07:06 | 5 attempt notu eklendi: RKE2 install script sessizce fail (binary kurmadı, systemd unit yok). Debug planı + workaround. |
