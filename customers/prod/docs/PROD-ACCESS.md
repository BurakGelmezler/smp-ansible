# SmartMessage PROD — Access Reference

**Version:** 1.0 | **Tarih:** 2026-05-01 | **Ortam:** PROD | **DC:** Bulutistan (Y)

> **Hand-maintained** — `customer-docs` role tarafından yazılmaz.
> VM envanteri + per-VM SSH cred için: `PROD-VM-INVENTORY-v1.0.md`.
> Bu dosya **uygulama/servis credential'ları + operasyonel erişim** içindir.

---

## 0. Status (2026-05-02 14:00)

| Tier | Durum |
|------|-------|
| Tier 0 — VM Hardening (13 VM) | ✅ TAMAMLANDI |
| Tier 1 — K8s cluster (3M + 4W RKE2; kubw-04 yarın) | ✅ TAMAMLANDI |
| Tier 2 — Vault HA + bootstrap | ✅ TAMAMLANDI (PKI + AppRole + 14 Prod_* secret seed) |
| Tier 3 — SeaweedFS + APGW common+cert+vault-agent + customer CA bundle | ✅ TAMAMLANDI |
| Tier 4 — APGW + ArgoCD app-of-apps | ✅ TAMAMLANDI (smp-api/router/ui/observability hepsi Running) |
| **kubw-04 reprovision + worker disk grow** | 🟡 **YARIN** (Bulutistan, ES storage 30→120Gi+ için) |
| smp-worker (ayrı onayla) | ⏳ EN SON (sen onay verince) |

**Açık aksiyonlar:**
1. **Bulutistan (yarın):** kubw-04'ü standart layout (48G xfs root + 100G ext4 /mnt/data) ile reprovision
2. **Bulutistan (yarın):** 4 worker VM diskini büyüt (ES storage'i 30→120Gi+ geri çıkarmak için)
3. **Bizden (Bulutistan sonrası):** `playbooks/storage-grow.yml --limit kube_worker` → /mnt/data extend
4. **Bizden:** kubw-04 Tier 0 + Tier 1 worker join (ansible)
5. **Bizden:** Longhorn 5 node reconcile + ES PVC 30→120Gi sync
6. **Acceptance test:** `swaks` SMTP test + ArgoCD app diff temiz + 5 node Longhorn replica spread
7. **smp-worker:** kullanıcı onayı sonrası deploy
8. **Cosmetic backlog:** Rancher 2.13.3 turtles auto-install disable (chart-level feature flag research + MR)

---

## 1. Ansible-Vault Password

```
Password: 2fzVP5LwVmI78EyIQkpR
File:     ~/.config/ansible/prod-vault-pass
```

---

## 2. K8s Cluster (planlanan)

| Key | Value |
|-----|-------|
| Environment | PROD |
| K8s Distribution | RKE2 v1.35.x (releases/v2.14.2.yml) |
| CNI | Cilium + Hubble v1.19.x (eBPF, kubeProxy replaced) |
| Ingress | rke2-ingress-nginx (hostNetwork) |
| Storage | Longhorn (default StorageClass) — NFS yok artık |
| OS | Rocky Linux 9.7 |
| Pod CIDR | 10.42.0.0/16 |
| Service CIDR | 10.43.0.0/16 |
| API Server | `https://10.51.165.160:6443` (kube-vip VIP) |
| Control-plane VIP | `10.51.165.160` (kube-vip, `ens192`) |
| VLAN | 10.51.165.0/24 (PROD) + 10.135.9.0/24 (DMZ) |

**Node tablo:** `PROD-VM-INVENTORY-v1.0.md §1`.

**RKE2 Token:** Tier 1 sırasında üretilir (`openssl rand -hex 32`), `vault.yml::vault_rke2_token`'a yazılır.

---

## 3. Public Load Balancer

| Public IP | Port | Backend | Backend Port |
|-----------|------|---------|--------------|
| 45.145.21.168 | 80 | prd-y-apgw-01/02 (10.135.9.50/51) | 80 |
| 45.145.21.168 | 443 | prd-y-apgw-01/02 | 443 |
| 45.145.21.168 | 25 | prd-y-apgw-01/02 | 30806 |
| 45.145.21.168 | 465 | prd-y-apgw-01/02 | 30816 |
| 45.145.21.168 | 587 | prd-y-apgw-01/02 | 30815 |

L4 LB; APGW nodes active/active. APGW arası keepalived YOK.

---

## 4. Public DNS (planlanan)

| Hostname | A Record | Notes |
|----------|----------|-------|
| api.smartmessage.com | 45.145.21.168 | API ingress |
| app.smartmessage.com | 45.145.21.168 | UI ingress |
| cdn.smartmessage.com | 45.145.21.168 | CDN (SeaweedFS S3 üzeri) |

DNS kayıtları **Tier 4 öncesi** açılmalı.

---

## 5. APGW (Tier 4'te kurulacak)

| Bilgi | Değer |
|-------|-------|
| Nodes | prd-y-apgw-01 (10.135.9.50), prd-y-apgw-02 (10.135.9.51) |
| TLS Cert | `*.smartmessage.com` wildcard (`certs/smartmessage.com/wildcard.{crt,key,pem}`) |
| TLS Mode | Tier 4 öncesi: static cert kopyala. Tier 4 sonrası: vault-agent KV (`smp/data/apgw_tls`) |
| HA | Public LB üstte → keepalived **kapalı** |
| CDN Host | cdn.smartmessage.com, `/var/cache/nginx/cdn` 20G |

---

## 6. SeaweedFS (Tier 3'te kurulacak)

| Bilgi | Değer |
|-------|-------|
| Cluster | 3 node distributed (master+volume+filer+s3 her node'da) |
| Nodes | 10.51.165.184/185/186 |
| Replication | 001 (1 ek kopya farklı volume server'da) |
| Master UI | `http://10.51.165.184:9333` |
| S3 Endpoint | `http://10.51.165.184:8333` |
| Filer | `http://10.51.165.184:8888` |
| S3 Admin | `swfs_admin` / Vault `Prod_Swfs_Admin` |
| S3 App | `swfs_app` / Vault `Prod_Swfs_App` |

---

## 7. Vault HA (Tier 2 ✅ 2026-05-01)

| Bilgi | Değer |
|-------|-------|
| Deployment | K8s HA Raft, **3 pod** (vault-0/1/2), namespace `smp-secret` |
| Helm Release | `vault` (chart `smp-helm/vault` v1.1.0, vendored hashicorp/vault 0.32.0) |
| Vault Version | **1.21.4** |
| External URL | `http://10.51.165.160:30820` (NodePort, kube-vip VIP) |
| K8s URL | `http://vault.smp-secret.svc.cluster.local:8200` |
| Storage | Raft (HA), Longhorn 10Gi data + 5Gi audit per pod |
| KV Engine | `smp/` (v2), planlanan path: `smp/prod/` |
| PKI Engines | Root CA + Intermediate CA (vault-bootstrap aktif etti) |
| AppRole | `pki-issue` (vault-agent için) |
| Cluster ID | `cd6cfe35-5bf9-73c0-f022-3ca82d30e08a` |

### 7.1 Credentials (vault.yml'da encrypted)

```
ansible-vault view customers/prod/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/prod-vault-pass
```

| Field | Değer (vault.yml'da encrypted) |
|-------|--------------------------------|
| vault_root_token | `hvs.tcxizwM0A9KG9eWF7D7PlM43` (also at `smp/system/root_token`) |
| vault_unseal_keys | 5 Shamir share, threshold 3 (vault.yml'da liste) |
| vault_pki_approle_role_id | `6a6861b5-5d56-eced-1d56-31b892ecea75` (also at `smp/system/ansible_pki_approle.role_id`) |
| vault_pki_approle_secret_id | `36a2e62b-95c8-2838-c5f6-e3fc6510068c` (also at `smp/system/ansible_pki_approle.secret_id`) |

### Vault Hierarchical Layout (Stage 1.1+2.1+3.1+3.2, seeded 2026-05-01)

PROD Vault'a DEV/UAT/ZRH pattern'ı yansıtıldı:

```
smp/data/
├── admin_ui/        5 entry  (placeholder: hubble_ui, prometheus, jaeger, longhorn, seaweed_ui)
├── certificates/    1 entry  (apgw_tls = *.smartmessage.com GoDaddy wildcard, notAfter 2027-01-27)
├── data_layer/      8 entry  (smp/prod/Prod_* legacy'den migrate - framework MR !182)
├── infrastructure/  3 entry + vm_root/* (13 entry)
└── system/          3 entry  (root_token, ansible_pki_approle, vault_unseal_keys)
```

`admin_ui/` rancher/argocd/grafana PROD'da deploy edilmediği için yok — deploy sonrası DEV/UAT/ZRH ile aynı entry'ler eklenecek. 5 placeholder şimdiden hazır (rotation Vault üzerinden).

`certificates/apgw_tls` PROD APGW Nginx TLS terminator için seedlendi (`*.smartmessage.com` wildcard, GoDaddy, notAfter 2027-01-27). Vault-agent KV mode kurulduğunda `vault kv put smp/certificates/apgw_tls @cert.pem ...` ile yenilenir; cert refresh artık repo commit gerektirmez. PROD'da `cert_password` / `kestrel_certpassword` entry'leri yok — cert+key dosyaları PFX-encrypted değil.

`smp/prod/Prod_<X>` legacy path'leri framework MR !182 deploy oluncaya kadar alias olarak kalıyor. Yeni app paketi cluster'a ulaştığında apps `smp/data/data_layer/<x>` okumaya başlar; 30g sonra eski path silinir.

### 7.2 Customer-provided data layer connection (Tier 2 sonrası → şimdi)
Sen vereceksin → `smp/prod/`'a yazılacak:
- `Prod_Sql_Default` — PostgreSQL connection (host:port + creds)
- `Prod_Sql_Replica`
- `Prod_Mongo_Default`
- `Prod_Mongo_History`
- `Prod_Redis_Default`
- `Prod_Rabbit_Default`
- + ilgili CA cert'leri K8s Secret olarak yüklenir (`pgsql-crt-secret`, vb.)

### Customer-provided data layer connection (Tier 2 sonrası)
Sen vereceksin → `smp/prod/`'a yazılır:
- `Prod_Sql_Default` — PostgreSQL connection (host:port + creds)
- `Prod_Sql_Replica`
- `Prod_Mongo_Default`
- `Prod_Mongo_History`
- `Prod_Redis_Default`
- `Prod_Rabbit_Default`
- + ilgili CA cert'leri K8s Secret olarak yüklenir (`pgsql-crt-secret`, vb.)

---

## 8. Observability (Tier 4 ✅ kuruldu, smp-observability namespace)

| Bileşen | URL (dış, NodePort) | URL (K8s internal) | Auth | Sürüm |
|---------|---------------------|---------------------|------|-------|
| Grafana | http://10.51.165.163:32080 | `kube-prometheus-grafana.smp-observability:80` | `admin` / `ZrhProd2026!Grafana` | 12.4.2 |
| Prometheus | http://10.51.165.163:31777 | `kube-prometheus-kube-prome-prometheus.smp-observability:9090` | noauth | v3.10.0 |
| Alertmanager | (ClusterIP only) | `kube-prometheus-alertmanager.smp-observability:9093` | noauth | (kube-prometheus-stack) |
| Elasticsearch | http://10.51.165.163:30909 | `elasticsearch-es-http.smp-observability:9200` | `elastic` / `Eoet7vk4DgNq741TCaHnvdmf` | 8.19.14 (ECK) |
| Kibana | http://10.51.165.163:30602 | `kibana-kb-http.smp-observability:5601` | `elastic` / `Eoet7vk4DgNq741TCaHnvdmf` | 8.19.14 (ECK) |
| Jaeger UI | http://10.51.165.163:31388 | `jaeger.smp-observability:16686` | noauth | 2.16.0 |
| OTel gRPC | `10.51.165.163:32417` | `otel-collector.smp-observability:4317` | — | contrib |
| OTel HTTP | `10.51.165.163:32418` | `otel-collector.smp-observability:4318` | — | contrib |
| APM Server | http://10.51.165.163:31200 | `apm-server.smp-observability:8200` | (ECK token) | 8.19.14 (ECK) |

> **Not (2026-05-01):** ECK ES `elasticsearch-data-elasticsearch-es-default-0` PVC 128GB faulted/detached durumda — Longhorn worker disk'leri 100GB, 128GB volume scheduling fail. Yarın disk grow sonrası schedule olacak. Kibana red/yellow → ES yeşil olunca düzelir.

### 8.1 Telemetry Topology

```
App ──OTLP──► OTel Collector ──► Jaeger (traces)
                              ──► Prometheus (metrics, remote write)
                              ──► Elasticsearch (traces + metrics + logs)
App ──Serilog──► Elasticsearch (logs, direct)
```

---

## 9. ArgoCD (Tier 4 ✅ kuruldu, smp-delivery namespace)

| Bilgi | Değer |
|-------|-------|
| URL HTTP | http://10.51.165.163:31080 |
| URL HTTPS | https://10.51.165.163:31443 |
| Admin | `admin` / `ZB-vxr7rkIn2-BQi` |
| Bcrypt hash | `$2a$10$69X.UX2I0WpaBr2ENfy2k.QnrEHlt2PObxaToa2u9DK/LswjqlwuK` |
| Sürüm | v3.3.5 |
| App-of-apps | `smp-helm/customers/prod/smp-delivery/parent-app.yaml` |

### 9.1 ArgoCD App Status (2026-05-01 22:00)

✅ Healthy: elastic-operator, haproxy, jaeger, kube-prometheus, rancher, vault-secrets-operator, vault-secret-syncs
⚠️ Degraded/Missing: keda, longhorn-system, smp-api, smp-router, smp-ui, smp-observability, smp-delivery
> smp-* app'leri yarın disk grow + ES PVC schedule sonrası reconcile olacak.

Sync sırası (yarın koşacak):
1. ✅ elastic-operator, longhorn-system (Tier 1'de)
2. ✅ kube-prometheus, jaeger, keda, rancher (Healthy)
3. ✅ haproxy (Healthy), smp-observability (ES PVC bekliyor)
4. 🟡 smp-delivery, smp-api, smp-router, smp-ui (full sync — yarın)
5. **smp-worker → ayrı onayla, EN SON**

---

## 9.5 Rancher (cattle-system namespace)

| Bilgi | Değer |
|-------|-------|
| Bootstrap admin | `admin` / `ZrhR@ncher2026!5ea4ec28` |
| Sürüm | 2.13.3 |
| Erişim | `kubectl -n cattle-system port-forward svc/rancher 8443:443` → https://localhost:8443 |

## 9.6 KEDA (keda namespace)

| Bilgi | Değer |
|-------|-------|
| Sürüm | 2.19.0 |
| Status | ⚠️ Degraded (smp-api workload PVC bekliyor; reconcile yarın) |

## 9.7 HAProxy (smp-ingress namespace) — Data Layer Proxy

| Bilgi | Değer |
|-------|-------|
| Stats UI | http://10.51.165.163:30989 |
| Admin | (vault'tan) |
| Sürüm | 3.3.5 |
| Backends NodePort | PG primary :30502, PG replica :30503, RMQ :32548, RMQ SSL :32134, RMQ Mgmt :32447 / SSL :31410 |

## 9.8 Longhorn (longhorn-system namespace)

| Bilgi | Değer |
|-------|-------|
| Sürüm | v1.11.1 |
| StorageClass (default) | `longhorn` |
| UI | ClusterIP only — `kubectl -n longhorn-system port-forward svc/longhorn-frontend 8080:80` → http://localhost:8080 |
| Replica count | 3 (her PVC için) |
| Disk path | `/mnt/data/longhorn` (her worker'da) |
| Worker disk (current) | 100GB ext4 — yarın grow olacak |

---

## 10. CDP Spark (mevcut, DOKUNULMAYACAK)

`prd-y-sprk-01/02/03` (10.51.165.205-207). Hardened (root SSH + password disabled cluster-wide; thor + `~/.ssh/thor_prod_spark_ed25519` ed25519 key only). Detay: `_archive/PROD-ACCESS-v1.0.md`.

---

## 11. Doruk MTA PROD (scope dışı, sonra)

`prd-x-kubm-01` + `prd-x-kubw-01..05` (10.111.73.x, 212.2.200.194-198 public). Bu işin scope'u dışında.

---

## 13. Data Layer (DIŞ — DOKUNULMAYACAK)

Bu altyapı **smp-ansible scope dışı**, mevcut üretim sistemleri. K8s pod'ları sadece **connection** kuracak (vault'tan creds, K8s Secret'tan CA cert).

| Bileşen | Endpoint | Vhost/DB | Vault path |
|---------|----------|----------|------------|
| PostgreSQL Patroni cluster | LSAPP-BLTPGR-01/02/03 (`10.51.165.177/178/179:5432`) | DB: `smpcampaign` (app) + `smpcommon` (shared); user: smpcampaign / smpcommon | `smp/prod/Prod_Sql_Default`, `Prod_Sql_Replica`, `Prod_Sql_Common_Default`, `Prod_Sql_Common_Replica` |
| RabbitMQ cluster | LSAPP-BLTRAB-01/02/03 (`10.51.165.202/203/204:5672`) | vhost=smartmessage, user=smartmessage | `smp/prod/Prod_Rabbit_Default` |
| Redis Sentinel (3-node) | `10.51.165.174/175/176:26379` | master=mymaster | `smp/prod/Prod_Redis_Default` |
| MongoDB ReplicaSet (3-node) | `10.51.165.122/123/124:27017` | replicaset=prod, user=odcsmp, db=smartmessage, SCRAM-SHA-1 | `smp/prod/Prod_Mongo_Default`, `Prod_Mongo_History` (per-app: `Prod_Mongo_Audience`, `Prod_Mongo_Permission`) |

K8s pod'lar `haproxy.smp-ingress.svc.cluster.local` üzerinden PG (5002 primary / 5003 replica) ve RMQ (5672) clusterlarına bağlanır. Mongo + Redis K8s pod'lar doğrudan cluster IP'lerine gider (HAProxy'den geçmez). TLS OFF tüm data layer için.

K8s HAProxy `replica_pgsql` backend'i Patroni-aware regex `(primary|replica)` ile çalışır — 2 replica fail durumunda primary read pool'una eklenir (cascade fail önler).

---

## 14. SeaweedFS (data, distributed)

| Bilgi | Değer |
|-------|-------|
| Cluster | 3 node distributed (master+volume+filer+s3 her node'da) |
| Nodes | 10.51.165.184/185/186 |
| Replication | 001 (1 ek kopya farklı volume server'da) |
| Master UI | http://10.51.165.184:9333 |
| S3 Endpoint | http://10.51.165.184:8333 |
| Filer | http://10.51.165.184:8888 |
| S3 Admin | `swfs_admin` — Vault `smp/prod/Prod_Swfs_Admin` |
| S3 App | `swfs_app` — Vault `smp/prod/Prod_Swfs_App` |

---

## 15. APGW (Tier 4 ✅ kuruldu)

| Bilgi | Değer |
|-------|-------|
| Nodes | prd-y-apgw-01 (10.135.9.50), prd-y-apgw-02 (10.135.9.51) |
| TLS Cert | `*.smartmessage.com` wildcard via vault-agent KV mode (`smp/data/apgw_tls`) |
| HA | Public LB üstte (`45.145.21.168`) → keepalived **kapalı** |
| CDN Host | cdn.smartmessage.com, `/var/cache/nginx/cdn` 20G |
| Test | `curl -I https://api.smartmessage.com/health` → 200 |

---

## 12. Change Log

| Tarih | Değişiklik |
|-------|------------|
| 2026-05-01 | v1.0 — İlk sürüm. customers/prod/ inventory + thor SSH key + vault password + 5 VM host_vars (encrypted) hazırlandı. Tier 0 öncesi. |
| 2026-05-01 | **Tier 0 → Tier 4 tamamlandı.** 13 VM hardened, RKE2 3M+5W, Vault HA + bootstrap, SeaweedFS, APGW, ArgoCD app-of-apps deploy. 4/14 ArgoCD app Healthy (kalanlar disk grow yarın bekliyor). |
| 2026-05-01 | **kubw-04 disk layout standardizasyonu** — Bulutistan teslim ettiği kubw-04, diğer 7 K8s node'undan farklı LVM layout ile geldi (70G xfs root + 93G xfs `/home`, `/mnt/data` mount yok). LVM reshape sırasında script çakıldı; node cluster'dan tamamen çıkarıldı, **yarın Bulutistan standart layout (48G xfs root + 100G ext4 /mnt/data) ile reprovision** edecek, sonra Tier 0 + Tier 1 worker join. |
| 2026-05-01 | **Worker disk grow planı** — ES `elasticsearch-data` PVC 128GB faulted (ReplicaSchedulingFailure: 100GB /mnt/data'lara sığmıyor). Yarın Bulutistan 4 worker disk büyütecek; `playbooks/storage-grow.yml` (idempotent: partprobe → growpart → pvresize → lvextend → resize2fs) ile online extend. |
| 2026-05-01 | `PROD-BOOKMARKS-v1.0.md` + `prod-bookmarks.html` — Tüm UI/API/NodePort + credential özet, browser bookmark export. |
| 2026-05-02 | **Vault path schema** — Framework PROD'da `smp/prod/Prod_<Tech>_<Name>` arıyor (audit log'la doğrulandı: Sql_Default, Sql_Replica, Sql_Common_Default/Replica, Mongo_Default/History/Audience/Permission, Rabbit_Default, Redis_Default, Redis_Mta, Elastic, Ftp_Default, S3_Default). Yeni framework kod (`smp/data_layer/`) PROD'a henüz deploy edilmedi → eski Prod_ prefix path'leri kullanılacak. Vault'ta 14 entry restore edildi. |
| 2026-05-02 | **K8s HAProxy backend IP fix (smp-helm MR !234)** — PROD K8s HAProxy yanlışlıkla ZRH IP'leriyle deploy edilmişti (10.51.165.20-22 PG, 10.51.165.29-31 RMQ). Gerçek backend'ler eklendi: PG `LSAPP-BLTPGR-01/02/03` (10.51.165.177-179:5432), RMQ `LSAPP-BLTRAB-01/02/03` (10.51.165.202-204). Chart `replica_pgsql` rstring `(primary\|replica)` ile Patroni-aware fallback (replica fail durumunda primary read pool'una eklenir). |
| 2026-05-02 | **PROD chart data layer override (smp-helm MR !237)** — `customers/prod/values/_data-layer.yaml`'a Zurich pattern user/db/host config eklendi (NO PASSWORDS — framework Vault'tan okur). Pod env'lar artık DEV defaults yerine PROD-specific değerlere sahip (User=smpcommon/smpcampaign, DB=smpcommon/smpcampaign, vhost=smartmessage, Mongo replicaSet=prod/SCRAM-SHA-1). `pullPolicy: Always` (dev-latest mutable tag için). |
| 2026-05-02 | **ES PVC 120Gi → 30Gi (smp-helm MR !239 + !241)** — Chart default 120Gi PROD worker'lara sığmıyor (max 65G free /mnt/data). Önce 50Gi (Longhorn over-provisioning 100% blokladı), sonra 30Gi'a düşürüldü. Longhorn `storage-over-provisioning-percentage: 200%` set. Disk grow sonrası storage 120Gi+'a geri çıkar. |
| 2026-05-02 | **Misc fixes** — vault-snapshot-token secret oluşturuldu (vault-raft-snapshot CronJob için), alertmanager-slack-webhook + alertmanager-ilert-prom-prod placeholder secrets, cattle-system 388 Error helm-operation pod cleanup, rancher-turtles app uninstalled + `rancher-turtles-version` setting boşaltıldı (auto-install loop'u kırıldı). |
| 2026-05-02 | **KEDA images mirror** — `keda-admission-webhooks:2.19.0` + `keda-metrics-apiserver:2.19.0` `ghcr.io/kedacore/*`'dan `registry.gitlab.com/smartmessage/platform-artifacts/*`'a skopeo ile mirror'landı. Mac → gitlab.com upload yavaş (30dk+ takıldı), PROD worker (kubw-01) üzerinde skopeo install + push 1dk altında tamamlandı. KEDA 5/5 Running. |
| 2026-05-02 | **CDN bucket** — SeaweedFS S3 PUT-on-write ile bucket auto-create yapar. Manuel bucket creation gereksiz. `cdn.smartmessage.com/` 403 (intentional dir-listing block); gerçek file path `/cdn/test.png` 404 dönmesi normal (henüz upload yok). |
| 2026-05-02 | **PROD LIVE** ✅ (smp-worker hariç) — 7 K8s node Ready (kubw-04 yarın), smp-api 13/13 Running (eventaction PG+Mongo+Rabbit Healthy), smp-router 2/2, smp-ui 1/1, smp-observability 23/23 (ES GREEN status, 3 nodes, 76 shards), smp-secret 5/5 Vault HA, KEDA 5/5, longhorn 43/43, kube-system 50/50. Tek artık: cattle-system rancher-turtles auto-install loop (4 cosmetic Error pod, Rancher 2.13.3 chart-level feature flag fix gerek — service-impact yok). |
