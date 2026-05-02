# PROD — Yarın için Runbook (2026-05-02)

> Bulutistan (a) kubw-04'ü standart disk layout ile reprovision edecek, (b) 4 worker'a disk grow yapacak. Bu doc o işler bittikten sonra adım adım koşulacak komutları içerir.

---

## Ön-koşul (Bulutistan'dan teyit alınacak)

- [ ] kubw-04 (10.51.165.166) Rocky 9.7 fresh install: 48G xfs root + 16G swap + 100G ext4 /mnt/data
- [ ] kubw-04 root pwd: `Prd@12Odc2026rAssa!!` (geçici), root SSH enabled (geçici)
- [ ] kubw-01/02/03/05 disk grow: sda 166G → 250G (örn) — `lsblk` ile yeni boyut görülüyor
- [ ] Hâlâ K8s API erişimi var (3 master + 4 worker hâlâ Ready)

---

## Adım 1 — Cluster sağlık snapshot (öncesi)

```bash
export KUBECONFIG=~/.kube/prod-direct-config
kubectl get nodes -o wide
kubectl -n longhorn-system get nodes.longhorn.io
kubectl -n longhorn-system get volumes.longhorn.io | grep -v healthy | head
kubectl -n smp-delivery get applications.argoproj.io
```

---

## Adım 2 — Worker disk grow (mevcut 4 worker)

```bash
cd ~/Documents/source/repos/devops-team/smp-ansible

# Önce dry-run
ansible-playbook -i customers/prod/k8s.yml \
  playbooks/storage-grow.yml \
  --limit kube_worker \
  --vault-password-file ~/.config/ansible/prod-vault-pass \
  --check --diff

# Gerçek koşum
ansible-playbook -i customers/prod/k8s.yml \
  playbooks/storage-grow.yml \
  --limit kube_worker \
  --vault-password-file ~/.config/ansible/prod-vault-pass
```

**Beklenen sonuç:** `df -h /mnt/data` her worker'da yeni boyutu gösterir (örn 100G → 180G).

**Longhorn rescan:**
```bash
# longhorn-manager 30s içinde DiskInfo polling ile yeni capacity'yi görür.
# Hızlandırmak için:
kubectl -n longhorn-system rollout restart daemonset longhorn-manager
kubectl -n longhorn-system get nodes.longhorn.io -o yaml | grep -E "name:|storageMaximum:" | head -20
```

---

## Adım 3 — kubw-04 Tier 0 (yeni VM bootstrap)

```bash
# Önce thor key'inin push edileceğini onayla:
ansible-playbook -i customers/prod/k8s.yml \
  playbooks/preflight.yml \
  --limit prd-y-kubw-04 \
  -e ansible_user=root \
  -e ansible_password='Prd@12Odc2026rAssa!!' \
  --vault-password-file ~/.config/ansible/prod-vault-pass

# vm-bootstrap (thor + ed25519 + SSH harden + per-host vault pwd set)
ansible-playbook -i customers/prod/k8s.yml \
  playbooks/vm-bootstrap.yml \
  --limit prd-y-kubw-04 \
  -e ansible_user=root \
  -e ansible_password='Prd@12Odc2026rAssa!!' \
  --vault-password-file ~/.config/ansible/prod-vault-pass

# OS update + reboot (önemli — kernel sync için)
ansible -i customers/prod/k8s.yml prd-y-kubw-04 -m ansible.builtin.dnf -a "name='*' state=latest" -b
ansible -i customers/prod/k8s.yml prd-y-kubw-04 -m ansible.builtin.reboot -b
```

---

## Adım 4 — kubw-04 Tier 1 (worker join)

```bash
# common role + RKE2 agent install + worker join
ansible-playbook -i customers/prod/k8s.yml \
  playbooks/kubernetes.yml \
  --limit prd-y-kubw-04 \
  --tags worker,common \
  --vault-password-file ~/.config/ansible/prod-vault-pass

# Cluster'a katıldı mı?
kubectl get nodes -w   # prd-y-kubw-04 Ready olana kadar izle
```

**Beklenen:** Cilium agent + ingress-nginx + Longhorn instance-manager + share-manager + csi-plugin pod'ları kubw-04'te otomatik launch.

---

## Adım 5 — Longhorn replica re-distribution

```bash
# Longhorn 5 node görüyor mu?
kubectl -n longhorn-system get nodes.longhorn.io
# 5 node hepsi Ready=True olmalı

# kubw-04'te /mnt/data/longhorn disk'i recognize edildi mi?
kubectl -n longhorn-system describe node.longhorn.io prd-y-kubw-04 | grep -A 5 "Disks:"

# Longhorn otomatik replica rebalance eder; manuel istersen:
# Settings → Replica Auto Balance → "best-effort"
# (Helm values'tan: defaultSettings.replicaAutoBalance: best-effort)
```

---

## Adım 6 — ES PVC + diğer detached PVC'leri kontrol et

```bash
# ES volume schedule oldu mu?
kubectl -n longhorn-system get volume.longhorn.io \
  pvc-a75e4a33-723e-47bc-bfc9-b2238b144b68 -o yaml | grep -E "robustness|state|conditions" -A 2

# Eğer hâlâ faulted: salvage gerekli
# kubectl -n longhorn-system patch volume.longhorn.io <name> --type=merge -p '{"spec":{"nodeID":""}}'
# UI'dan "Salvage" da denenebilir

# vault-snapshots PVC
kubectl -n smp-secret get pvc vault-snapshots
# attach edilmişse OK, değilse pod restart:
kubectl -n smp-secret rollout restart statefulset vault

# Tüm PVC'leri kontrol
kubectl get pvc -A | grep -v Bound
```

---

## Adım 7 — ArgoCD smp-* apps reconcile

```bash
argocd login 10.51.165.163:31080 \
  --username admin \
  --password 'ZB-vxr7rkIn2-BQi' \
  --insecure --grpc-web

# OutOfSync olan smp-* app'leri sync et (smp-worker hariç)
for app in smp-observability smp-delivery smp-api smp-router smp-ui longhorn-system; do
  argocd app sync $app --prune
done

# Healthy olmasını bekle
argocd app wait smp-api smp-router smp-ui smp-observability --health --timeout 600
```

---

## Adım 8 — Acceptance test seti

```bash
# Cluster
kubectl get nodes                                        # 8/8 Ready
kubectl get pods -A | grep -v "Running\|Completed"      # boş olmalı (veya çok az)

# Vault
curl -s http://10.51.165.160:30820/v1/sys/health | jq

# Longhorn
kubectl -n longhorn-system get nodes.longhorn.io        # 5 node Ready
kubectl get pvc -A | grep -v Bound                      # boş olmalı

# Observability
curl -sI http://10.51.165.163:31777                     # Prometheus 200
curl -sI http://10.51.165.163:32080                     # Grafana 302
curl -sI http://10.51.165.163:30602                     # Kibana 302
curl -sI http://10.51.165.163:31388                     # Jaeger 200
curl -s "http://elastic:Eoet7vk4DgNq741TCaHnvdmf@10.51.165.163:30909/_cluster/health" | jq

# APGW (public)
curl -I https://api.smartmessage.com/health             # 200
curl -I https://app.smartmessage.com/health             # 200
curl -I https://cdn.smartmessage.com/                    # 200/404

# SMTP
swaks --to test@example.com --server 45.145.21.168:25 --from monitor@smartmessage.com

# ArgoCD
argocd app list                                          # Tüm Synced & Healthy (smp-worker hariç)
```

---

## Adım 9 — DURAK ⛔

**Sen ayrı onay vermeden smp-worker deploy ETME.**

Onay sonrası:
```bash
argocd app create smp-worker -f smp-helm/customers/prod/smp-delivery/smp-worker.yaml
argocd app sync smp-worker --prune
argocd app wait smp-worker --health --timeout 900
```

---

## Olası sorunlar & çözümler

### Worker disk grow başarısız (lvextend hata "matches existing size")
- Disk büyümediği anlamına gelir. ESXi tarafında `Edit Settings → Hard disk → +N GB` yapıldığını teyit et.
- VM içinden: `dmesg | tail` → yeni disk boyutu görüldü mü?
- `partprobe` ya da `echo 1 > /sys/block/sda/device/rescan`

### kubw-04 join olmadı (hâlâ NotReady)
- `journalctl -u rke2-agent -f` (kubw-04 üstünde)
- Token mismatch: `cat /var/lib/rancher/rke2/server/node-token` (kubm-01'de) → `/etc/rancher/rke2/config.yaml` (kubw-04'te)
- Firewall: 6443/9345/10250/2379-2381 açık olmalı

### ES PVC hâlâ faulted (disk grow sonrası bile)
- Volume size check: `kubectl -n longhorn-system get volume.longhorn.io pvc-a75e4a33-... -o yaml | grep size`
- Worker disk free space: `df -h /mnt/data` her worker'da → 128GB+ free olmalı
- Longhorn settings → Default Settings → Replica Auto Balance: `best-effort`
- Manuel replica delete + recreate: `kubectl -n longhorn-system delete replica.longhorn.io <name>`

### ArgoCD smp-api hâlâ Degraded
- `kubectl -n smp-api get pods` — CrashLoopBackOff sebebi?
- `kubectl -n smp-api logs <pod> --tail=50` — config/env hata?
- `kubectl -n smp-api describe pod <pod>` — PVC/Secret/ConfigMap eksik?
- smp-eventaction'ın Tier 1 öncesi DLL plugin loading sorunu var (recovery PVC ile ilgili olabilir, smp-common-api-recovery Terminating durumda).
