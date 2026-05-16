# SmartMessage PROD MTA — Access Reference

**Version:** 1.0 | **Tarih:** 2026-05-11 | **Ortam:** PROD MTA | **DC:** Doruk Net (X)

> **Hand-maintained** — `customer-docs` role tarafından yazılmaz.
> VM envanteri + per-VM SSH cred için: `PROD-MTA-VM-INVENTORY.md`.
> Disaster recovery için: `disaster-recovery/`.
> Bu dosya **uygulama/servis credential'ları + operasyonel erişim** içindir.

---

## 0. Status (2026-05-11)

| Bileşen | Durum |
|---------|-------|
| K8s cluster (**3M + 5W**, RKE2 **v1.35.4+rke2r1**) | ✅ Çalışıyor (3-master HA, 2026-05-12 kubm-03 join) |
| Kernel | ✅ 5.14.0-611.54.1.el9_7 (Rocky 9.7 latest, 2026-05-12 rolling update) |
| Cilium HelmChartConfig fix | ✅ Uygulandı |
| smp-mta workload (DaemonSet + TSA + Dragonfly + mgmt) | ✅ Çalışıyor |
| smp-observability (ECK ES + Kibana + Prometheus + Grafana + Jaeger + OTel) | ✅ Çalışıyor |
| ArgoCD | ✅ Kurulu (2026-05-12, NodePort 31080) |
| **Vault HA (Raft 3-pod)** | ✅ Kurulu (2026-05-12, `smp-secret` ns, NodePort 30820) |
| **VSO (vault-secrets-operator)** | ✅ Kurulu (4 VaultStaticSecret sync) |
| **Longhorn** | ✅ Kurulu (2026-05-12, Vault PVC'leri + diğer) |
| **kube-vip ARP VIP** | ✅ `10.111.73.10:6443` (2026-05-13) |
| **cert_provider** | ✅ **vault** (PKI mount + kestrel-app role, 2026-05-13) |
| Filebeat (kumomta log → ES) | ✅ ECK Beat (2026-05-12) |
| Alertmanager Slack/iLert | ✅ Aktif (2026-05-12) |
| Rancher | ⏳ Kurulmadı (open task) |

**Açık konular:**
1. ~~`mta-ips.sh` 5 worker'da BOZUK~~ — 2026-05-12 fix
2. PTR records `smrtmsg.com` → `aka.sm` geçişi bekliyor (DC network team — sen)
3. ~~Tek master, kube-vip yok~~ — 2026-05-13 3-master + kube-vip aktif
4. DKIM private key off-cluster backup (Vault'ta var, ek physical backup)
5. ~~Filebeat / Fluent Bit kurulmadı~~ — 2026-05-12 kuruldu
6. kubm-02, kubm-03, kubw-04 root/thor password rotation (`Odc123456!` placeholder)
7. DKIM DNS TXT record (`dkim._domainkey.aka.sm`) — Orçun task

---

## 1.0. HashiCorp Vault (2026-05-12 kuruldu)

| Bilgi | Değer |
|-------|-------|
| Dış URL (NodePort) | `http://10.111.73.10:30820` (kube-vip VIP, her node'dan) |
| K8s URL | `http://vault.smp-secret.svc.cluster.local:8200` |
| Namespace | `smp-secret` |
| **Root Token (no expiry)** | `hvs.RsmuUSrDIqPfDU8neRmt29wl` (mirror at `smp/system/root_token`) |
| Version | 1.21.4 |
| Storage | **Raft (HA, 3-pod StatefulSet)** — Longhorn PVC (data 10Gi + audit 5Gi her pod) |
| Topology | vault-0/1/2 (leader değişebilir, kube-vip API VIP üstünden erişim) |
| KV Engine | `smp/` (v2) |
| PKI | `pki/` (Root CA, 10y) + `pki_int/` (Intermediate CA, 5y), `kestrel-app` role |
| K8s Auth | `kubernetes/` backend + 2 role (`smp-app`, `vault-secrets-operator-role`) |
| Seal Type | Shamir (5 shares, threshold 3) |
| Chart | smp-helm `vault/` + `customers/prod-mta/values/vault.yaml` (PR #842) |

### Unseal Keys (5/3 Shamir)

> 2026-05-12 fresh init (PROD-MTA cluster ilk Vault kurulumu). **Bu key'ler tek geçerli set.**
> Vault sealed gelirse (master reboot vb. sonrası): her pod için 3 key gir → `vault operator unseal <K>`.

| # | Key (b64) |
|---|-----------|
| 1 | `R2Zk4TQtZ1xysnKNglLLEyupjUTsvXDqZDFb7cLFtWlZ` |
| 2 | `LhW/Ga1kiUDv61EbGUV5LHLJ/aZ7tWcxoaFiMDGpHfqD` |
| 3 | `tfjqgwLwhoPbHYc6RqM9PmlPR0Pe+xSFcze7IEvgpp9d` |
| 4 | `pyOMJrdDNPIzBg3303Qwc6Cl7O7cyMBXyVOsR9W5j44G` |
| 5 | `tT/gtw93oKqSsX9tLNGK6/YZ/bynQnBmx1zIjv020LMY` |

### Vault Seed Paths (mevcut entry'ler)

| Kategori | Path | İçerik |
|----------|------|--------|
| system | `smp/system/root_token` | Root token mirror (yukarıda) |
| system | `smp/system/dkim_aka_sm` | DKIM private key (selector=dkim) |
| data_layer | `smp/data_layer/redis_mta` | Dragonfly password |
| data_layer | `smp/data_layer/elastic` | Elasticsearch elastic user pass |
| data_layer | `smp/data_layer/smpmta_dkim_keys` | DKIM key Secret (VSO sync → `smp-mta/smpmta-dkim-keys`) |
| data_layer | `smp/data_layer/smpmta_secrets` | mgmt UI creds (VSO sync → `smp-mta/smpmta-secrets`) |
| infrastructure | `smp/infrastructure/rke2_token` | RKE2 cluster join token |
| infrastructure | `smp/infrastructure/github_imagepull` | GitHub PAT (mehmet-kanus_smp) |
| infrastructure | `smp/infrastructure/github_imagepull_dockerconfig` | dockerconfigjson (VSO sync × 2 ns) |
| infrastructure | `smp/infrastructure/alertmanager_slack` | Slack webhook URL (#smp-common-dev TEMP) |
| infrastructure | `smp/infrastructure/alertmanager_ilert` | iLert Prometheus webhook URL |
| infrastructure | `smp/infrastructure/vm_root/prd-x-{kubm-01,02,03,kubw-01..05}` | per-VM root + thor passwords (8 host) |
| infrastructure | `smp/infrastructure/ssh_keys/prod_thor` | Cluster SSH ed25519 private+public key |
| admin_ui | `smp/admin_ui/grafana` | admin:`PrdMta2026!Grafana` |
| admin_ui | `smp/admin_ui/elasticsearch` | elastic:ECK-rotated |
| admin_ui | `smp/admin_ui/smpmta_console` | mgmt UI admin:`BKcCajZQZ5UIBD2Aqyufa` |

### Erişim örnekleri

```bash
# UI: http://10.111.73.10:30820 (VIP) — root token ile login

# CLI inside cluster:
kubectl -n smp-secret exec vault-0 -- env VAULT_TOKEN=hvs.RsmuUSrDIqPfDU8neRmt29wl \
  vault kv get smp/data_layer/redis_mta

# Unseal sonrası restart (sealed durumda):
for K in R2Zk4TQtZ1xys... LhW/Ga1kiUDv... tfjqgwLwhoPbH...; do
  for POD in vault-0 vault-1 vault-2; do
    kubectl -n smp-secret exec $POD -- vault operator unseal "$K"
  done
done
```

> ⚠️ Bu bilgiler MD + Vault'ta DUPLIKE (DEV pattern). Re-init/rekey yapılırsa her iki yere de resync zorunlu.

---

## 1. Ansible-Vault Password

```
Password file: ~/.config/ansible/prod-mta-vault-pass   (operator Mac, chmod 600)
```

⚠️ Bulutistan PROD'un vault password'ünden AYRI.

---

## 2. K8s Cluster

| Key | Value |
|-----|-------|
| Environment | PROD MTA |
| K8s Distribution | RKE2 v1.35.4+rke2r1 |
| CNI | Cilium v1.19.1 (eBPF, kubeProxy replaced) |
| Ingress | rke2-ingress-nginx (default, hostNetwork) |
| Storage | Local PV (no Longhorn) |
| OS | Rocky Linux 9.7 |
| Pod CIDR | 10.42.0.0/16 |
| Service CIDR | 10.43.0.0/16 |
| **API Server** | `https://10.111.73.70:6443` (kubm-01 direct, no kube-vip) |
| Control-plane VIP | — (tek master) |
| VLAN cluster | 73 (10.111.73.0/24) |
| VLAN public | 376 (212.2.200.192/27 + 212.2.203.0/24) |

**Node tablo:** `PROD-MTA-VM-INVENTORY.md §1`.

### NodePort URL'lerinde `$NODE`

Bu dokümandaki `$NODE` placeholder = **herhangi bir worker IP**. NodePort
servisleri tüm worker'larda dinler, master'da değil. Pratik:

```
$NODE = 10.111.73.71   # kubw-01 — bu doc'taki tüm örneklerde kullanılan
        10.111.73.72   # kubw-02
        10.111.73.73   # kubw-03
        10.111.73.74   # kubw-04
        10.111.73.75   # kubw-05
```

Master IP'si (10.111.73.70) **NodePort için kullanılmaz** — sadece K8s API
endpoint'i (`:6443`). NodePort servisleri master'a `nodeSelector: role=mta`
yüzünden gelmez (smpmta DaemonSet), Grafana/Prom/Kibana ise master taint
yüzünden master'a schedule olmaz.

### Kubeconfig

```bash
# Operator Mac:
export KUBECONFIG=~/.kube/prod-mta-config
kubectl get nodes
# 1 master + 5 worker, hepsi Ready

# Master üzerinde:
sudo cat /etc/rancher/rke2/rke2.yaml
```

### RKE2 Token

```
K10921b5c7cbb2091bcb41501321ee74ede227690d9638e5ad5fee9f344f395d4a5::server:61e8098cb7b4f58a42b4e50c1b57a234
```

(Worker join için. Master'da: `cat /var/lib/rancher/rke2/server/node-token`)

### Cilium HelmChartConfig override (kritik)

`kube-system/rke2-cilium` HelmChartConfig şu değerleri içerir (DOKUNULMAZ):

```yaml
kubeProxyReplacement: true
k8sServiceHost: 10.111.73.70           # ⚠️ Master IP — değişirse Cilium 4900+ restart
k8sServicePort: 6443
hubble:
  metrics:
    dashboards:
      namespace: smp-observability     # ⚠️ Standard "observability" değil!
```

Detay: `disaster-recovery/03-k8s-cluster.md`.

---

## 3. Public Outbound (SMTP Egress)

**Public LB / API Gateway YOK** — SMTP outbound direkt worker public NIC'lerden çıkıyor.

| Worker | Public IP (ens224) | dummy0 source IP'leri |
|--------|---------------------|------------------------|
| kubw-01 | 212.2.200.194 | 25 IP (200.{162-171} + 203.{146-158, 162-163}) |
| kubw-02 | 212.2.200.195 | 24 IP (200.{172-181} + 203.{164-177}) |
| kubw-03 | 212.2.200.196 | 24 IP (200.{182-190, 200} + 203.{178-190, 194}) |
| kubw-04 | 212.2.200.197 | 24 IP (200.{201-210} + 203.{195-208}) |
| kubw-05 | 212.2.200.198 | 24 IP (200.{211-220} + 203.{209-222}) |

**Public Gateway:** 212.2.200.193
**Outbound SMTP ports:** 25 (plain), 465 (SMTPS), 587 (submission) — kumomta esmtp_listener `0.0.0.0:25`

---

## 4. Public DNS (aka.sm)

| Tip | Host | Değer | Durum |
|-----|------|-------|-------|
| A | `mx.aka.sm` | 45.145.21.148 | ✅ Bounce MX target |
| A | `mta1-mta508.aka.sm` | per-IP | ⏳ Aktif 42 IP için, geri kalan IronPort kapatılınca |
| MX | `b.aka.sm` | `10 mx.aka.sm` | ✅ Bounce subdomain |
| MX | `aka.sm` | `10 mx.aka.sm` | ✅ Ana domain |
| TXT | `aka.sm` | `v=spf1 include:spf.aka.sm -all` | ✅ SPF |
| TXT | `spf.aka.sm` | `v=spf1 ip4:212.2.200.0/24 ip4:212.2.203.0/24 -all` | ✅ |
| TXT | `b.aka.sm` | `v=spf1 ip4:212.2.200.0/24 ip4:212.2.203.0/24 -all` | ✅ |
| TXT | `default._domainkey.aka.sm` | `v=DKIM1; k=rsa; p=...` | ✅ DKIM (Dragonfly'da senkron) |
| TXT | `_dmarc.aka.sm` | `v=DMARC1; p=quarantine; rua=...` | ✅ quarantine (warmup sonrası `reject`) |
| **PTR** | `212.2.200.x / 212.2.203.x` | `mta{N}.aka.sm` | ⚠️ **PENDING** (smrtmsg.com → aka.sm, DC network team) |

Detay: `disaster-recovery/07-dns-ip-allocation.md`.

---

## 5. MTA Management Console

| Bilgi | Değer |
|-------|-------|
| URL (dış) | `http://10.111.73.71:30880` |
| URL (K8s) | `http://smp-mta-management.smp-mta.svc.cluster.local` |
| Admin user | `admin` |
| Admin password | `SmMta2027!Admin` |
| Basic auth header | `Basic YWRtaW46U21NdGEyMDI3IUFkbWlu` |
| Image (chart hedefi) | `ghcr.io/smartmessage/smp-mta-management-api:dev-latest` (DEV ile aynı, GitHub Container Registry) |
| Image (live cluster — eski) | `registry.gitlab.com/smartmessage/development-team/smp.mta.management-repo/smp-mta-management:dev-ab9da843` ⚠️ helm upgrade ile ghcr'ye geçer |
| Pull secret (chart hedefi) | `github-imagepull` |
| Pull secret (live cluster — eski) | `gitlab-registry` ⚠️ helm upgrade öncesi `github-imagepull` kopyalanmalı (DEV'den) |
| Replicas | 1 (PROD'da 2 olmalı — values drift) |

Health check:
```bash
curl -u admin:SmMta2027!Admin http://10.111.73.71:30880/api/health
# {"status":"ok"}
```

API endpoints:
- `POST /api/sources` — Source ekle (Dragonfly `mta:sources:<name>`)
- `POST /api/pools` — Pool ekle (`mta:pools:<name>`)
- `POST /api/dkim` — DKIM key generate (`mta:dkim:<domain>`)
- `POST /api/suppression/add` — Suppression list'e ekle
- `POST /api/blocks/from` / `POST /api/blocks/recipient` — Block ekle
- Detay: `disaster-recovery/06-dragonfly-schema.md` "Mgmt console'dan yazılan key'ler"

---

## 6. Dragonfly (Redis)

| Bilgi | Değer |
|-------|-------|
| Service (cluster) | `dragonfly.smp-mta.svc.cluster.local:6379` |
| Service (NodePort) | `10.111.73.71:31379` (her worker) |
| Password | `cozavAwEjicDreeezH0D` |
| Mgmt connection string | `dragonfly:6379,password=cozavAwEjicDreeezH0D,abortConnect=false` |
| PV pin | `prd-x-kubw-02` (`/data/dragonfly-persistent`, local PV 20Gi) |
| Image | `docker.dragonflydb.io/dragonflydb/dragonfly:latest` |

CLI:
```bash
kubectl -n smp-mta exec -it deploy/dragonfly -- \
  redis-cli -a cozavAwEjicDreeezH0D

# Tüm MTA key'leri
KEYS mta:*

# Schema detayı: disaster-recovery/06-dragonfly-schema.md
```

### Snapshot (manuel BGSAVE)

```bash
kubectl -n smp-mta exec deploy/dragonfly -- \
  redis-cli -a cozavAwEjicDreeezH0D BGSAVE

# Snapshot dosyası: /data/dump.rdb (prd-x-kubw-02 host'ta /data/dragonfly-persistent/dump.rdb)
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.72 'sudo ls -la /data/dragonfly-persistent/'
```

### Off-cluster backup

```bash
# kubw-02'den scp ile çek
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.72 \
  'sudo tar czf /tmp/dragonfly-$(date +%F).tgz /data/dragonfly-persistent'
scp prd-x-kubw-02:/tmp/dragonfly-*.tgz <secure-backup-location>/
```

---

## 7. Observability (smp-observability namespace)

### 7.1 Grafana

| Bilgi | Değer |
|-------|-------|
| URL | `http://10.111.73.71:32080` |
| Admin user | `admin` |
| Admin password | `PrdMta2026!Grafana` (kube-prometheus-grafana secret) |
| Dashboards folder | `SmartMessage` |
| Dashboards | **SmartMessage - MTA**, **SMP Dragonfly**, **Nginx API Gateway** (2026-05-11 chart kaynaktan apply) |

```bash
# Admin password al
kubectl -n smp-observability get secret kube-prometheus-grafana \
  -o jsonpath='{.data.admin-password}' | base64 -d
```

### 7.2 Prometheus

| URL | `http://10.111.73.71:31777` |
| Auth | noauth |
| Retention | 15d default |
| PV | `prometheus-data-pv` (20Gi, kubw-01) |

### 7.3 Elasticsearch (ECK)

| URL | `http://10.111.73.71:30909` |
| User | `elastic` |
| Password (2026-05-11) | `EoJhPgUpRLeDItNenk80tWOD` |
| Version | 8.18.0 |
| Cluster health | yellow (single-node, replica yok — beklenen) |

```bash
# ECK rotates password — geçerli olanı al:
kubectl -n smp-observability get secret elasticsearch-es-elastic-user \
  -o jsonpath='{.data.elastic}' | base64 -d
```

⚠️ ECK her cluster reinstall'da yeni password üretir. Mgmt console env var (`management.elasticPassword`) bu değerle güncel olmalı — şu an in-sync.

### 7.4 Kibana

| URL | `http://10.111.73.71:30602` |
| User | `elastic` (yukarıdaki Elasticsearch password) |
| Version | 8.18.0 |

### 7.5 Jaeger

| URL | `http://10.111.73.71:31388` |
| Auth | noauth |
| Storage | internal (in-memory chart default) |
| Version | 2.16.0 |

### 7.6 OTel Collector

| gRPC | `10.111.73.71:31600` |
| HTTP | `10.111.73.71:30525` |
| Version | 0.147.0 |

Pipeline:
```
App ─OTLP→ otel-collector ┬→ Jaeger        (traces)
                          ├→ Prometheus    (metrics, remote_write)
                          └→ Elasticsearch (traces/metrics)
```

### 7.7 Hubble UI (Cilium)

| URL | `http://10.111.73.71:31235` |
| Auth | noauth |
| Version | v1.19.1 |

---

## 8. Helm Releases

```bash
helm list -A
```

| Release | Namespace | Chart | Versiyon | Açıklama |
|---------|-----------|-------|----------|----------|
| `smp-mta` | smp-mta | smp-mta | v25+ | smpmta DaemonSet + TSA + Dragonfly + mgmt console |
| `elastic-operator` | smp-observability | eck-operator | 3.3.2 | ECK CRD'ler |
| `kube-prometheus` | smp-observability | kube-prometheus-stack | 82.17.0 | Prometheus + Grafana + Alertmanager |
| `jaeger` | smp-observability | jaeger | 4.6.0 | Distributed tracing |
| `otel-collector` | smp-observability | opentelemetry-collector | 0.147.1 | OTLP collector |

### smp-mta upgrade
```bash
cd smp-helm
helm upgrade smp-mta ./smp-mta -n smp-mta \
  -f smp-mta/values.yaml \
  -f customers/prod-mta/values/smp-mta.yaml
```

---

## 9. Critical Secrets

| Secret | Namespace | İçerik | Yedek |
|--------|-----------|--------|-------|
| `gitlab-registry` | smp-mta | GitLab pull token (.dockerconfigjson) | rotation Vault'a planlı |
| `smpmta-dkim-keys` | smp-mta | DKIM private key(s) per domain | ⚠️ **off-cluster backup ŞART** |
| `smpmta-secrets` | smp-mta | mgmt console UI auth | base64 plaintext |
| `elasticsearch-es-elastic-user` | smp-observability | ECK elastic user | ECK auto-rotated |
| `kube-prometheus-grafana` | smp-observability | Grafana admin | helm-managed |

### DKIM keys backup
```bash
kubectl -n smp-mta get secret smpmta-dkim-keys -o yaml > smpmta-dkim-keys-$(date +%F).yaml
# Bu dosyayı secure off-cluster storage'a koy (1Password, Vault vb.)
```

---

## 10. K8s Workload Detayı (smp-mta namespace)

```bash
kubectl -n smp-mta get all
```

| Kaynak | Tür | Replica | Açıklama |
|--------|-----|---------|----------|
| `smpmta` | DaemonSet | 5 (her worker'da 1) | kumomta SMTP (hostNetwork, port 25/465/587) |
| `smpmta-tsa` | StatefulSet | 2 | Traffic Shaping Automation (HTTP 8008) |
| `dragonfly` | Deployment | 1 | Redis-uyumlu state (PV pin kubw-02) |
| `smp-mta-management` | Deployment | 1 | UI + API (NodePort 30880) |

Service'ler:
- `smpmta-headless` — mgmt console MTA'lara DNS A record ile ulaşır
- `smpmta-tsa-headless` — TSA peer discovery
- `dragonfly` — ClusterIP 6379 + NodePort 31379

---

## 11. Operasyonel Komutlar

### MTA pod restart (Lua policy reload)
```bash
kubectl -n smp-mta rollout restart daemonset/smpmta
kubectl -n smp-mta rollout status daemonset/smpmta
kubectl -n smp-mta logs daemonset/smpmta --tail=50 | grep -i "init\|loaded"
```

### TSA restart
```bash
kubectl -n smp-mta rollout restart statefulset/smpmta-tsa
```

### Mgmt console restart
```bash
kubectl -n smp-mta rollout restart deploy/smp-mta-management
```

### Dragonfly restart (data kalır — PV)
```bash
kubectl -n smp-mta rollout restart deploy/dragonfly
```

### etcd snapshot (manuel)
```bash
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.70
sudo rke2 etcd-snapshot save --name manual-$(date +%Y%m%d-%H%M)
sudo ls -la /var/lib/rancher/rke2/server/db/snapshots/
```

### Cilium status
```bash
kubectl -n kube-system exec ds/cilium -- cilium status --brief
kubectl -n kube-system get pods -l k8s-app=cilium
```

### SMTP test (worker public IP üzerinden)
```bash
nc 212.2.200.200 25
# Beklenen: 220 mta.aka.sm ESMTP
```

### Grafana dashboard güncelle (chart kaynaktan)
```bash
cd smp-helm
# 3 dashboard render + apply (smp-observability chart'tan)
for name in smp-mta smp-dragonfly nginx-apigateway; do
  cat > /tmp/cm-$name.yaml <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: grafana-dashboard-$name
  namespace: smp-observability
  labels: { grafana_dashboard: "1", app.kubernetes.io/part-of: smp-observability }
  annotations:
    k8s-sidecar-target-directory: /tmp/dashboards/SmartMessage
    grafana_folder: SmartMessage
data:
  $name.json: |-
EOF
  sed 's/^/    /' "smp-observability/files/dashboards/$name.json" >> /tmp/cm-$name.yaml
done
kubectl apply --server-side --field-manager=smp-observability-dashboards \
  --force-conflicts -f /tmp/cm-smp-mta.yaml -f /tmp/cm-smp-dragonfly.yaml \
  -f /tmp/cm-nginx-apigateway.yaml
```

---

## 12. Acil Müdahale

### MTA kuyrukta bekleyen mail görme
```bash
# Pod içinden:
kubectl -n smp-mta exec -it daemonset/smpmta -- kcli queue summary
kubectl -n smp-mta exec -it daemonset/smpmta -- kcli queue list
```

### Bir IP'yi pool'dan çıkar (acil — kötü reputation)
```bash
# Dragonfly'dan sources içindeki entry'yi sil
kubectl -n smp-mta exec -it deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' DEL 'mta:sources:src-200-205'
# Mgmt console UI'dan source_list + pool entries güncelle (alternatif)
# kumomta hot-reload: DaemonSet restart
kubectl -n smp-mta rollout restart daemonset/smpmta
```

### Email'i acil suppression
```bash
kubectl -n smp-mta exec -it deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SADD mta:suppression_list 'user@example.com'
# Lua policy SISMEMBER ile drop eder, restart gerekmez
```

### Cluster ssh
```bash
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.70    # master
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.71    # kubw-01
# ... 72/73/74/75
```

---

## 13. ESXi / vCenter (Doruk DC)

| Bilgi | Değer |
|-------|-------|
| Host | ESXi 82 (`10.111.109.82`) |
| Web UI | `https://10.111.109.82/ui` |
| Credentials | `root` / `odc1804!` |
| vCenter | `https://10.111.109.150/sdk` |
| vCenter user | `administrator@vsphere.local` / `Px6kTv8Yz1JsA/SM` |
| Datacenter | `Doruk` |

(Detay: `PROD-MTA-VM-INVENTORY.md §4` + root CLAUDE.md "VMware ESXi Hosts")

---

## 14. Acil İletişim

| Konu | Sahip |
|------|-------|
| MTA deliverability / IP reputation | Oğuz |
| DNS / PTR (Doruk DC ekibi) | Network team @ Doruk |
| ESXi / VM provisioning | Oğuz |
| K8s cluster | Oğuz |
| GitLab / GitHub repos | Oğuz |

---

## 15. Change Log

| Tarih | Değişiklik | Yapan |
|-------|-----------|-------|
| 2026-05-11 | v1.0 — İlk ACCESS dosyası. 3 Grafana dashboard (chart kaynaktan) apply. Backup + DR docs eklendi. | OK |
| 2026-05-10 | Cilium HelmChartConfig fix (k8sServiceHost + dashboards.namespace) — 4900 restart fix | OK |
| 2026-04-07 | Cluster rebuild — 5 worker provisioned | OK |
| 2026-04-?? | İlk PROD MTA cluster deploy (Doruk DC) | OK |
