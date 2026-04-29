# DEV Ortami — Kalan Tasklar

**Tarih:** 2026-04-18 | **Guncelleme:** 2026-04-29 — smp-router namespace split + Open-Click/bounce pipeline + ES recovery + KumoMTA DaemonSet tamam.

---

## 🟡 Orta Oncelik

### 1. K8s Ghost Node: smstg-kubm01
**Durum:** Master OS hostname degistirdikten sonra K8s'te eski etcd member entry kaldi. Aktif kontrol duzlemi pod'lari (etcd, kube-apiserver, controller-manager, scheduler, cilium) `smstg-kubm01` nodeName'inde pinned. `kubectl delete node` etcd split-brain riski. Cozum: master full RKE2 reinstall (~30dk maintenance window).

### 2. ATST VM rebuild (Rocky 9.7)
**Durum:** 4 VM (DEV-X-ATST-01..04, 10.111.46.140-143) su anda CentOS 9 ve SSH cred kayip. Hedef: Rocky 9.7'ye OS upgrade + ayni IP + ayni isim + ayni cred + thor sudoers + passwordless SSH key.

**Onerilen:** Gece batch — destroy + recreate via vCenter + cloud-init kickstart.

---

## 🟢 Dusuk Oncelik

### 3. Vault PKI role'leri UAT/PROD icin
**Durum:** DEV'de PKI roles `*.smartmessage.com` wildcard'lari icerir. UAT/PROD Vault instance'larinda ayni guncelleme gerekli.

### 4. MSSQL OS hostname mismatch
**Durum:** OS hostname `dev-x-msql-01` ama MSSQL internal SERVERNAME hala `SMSTG-SQL01`. `sp_dropserver` + `sp_addserver` ile guncelle (cosmetic, calisma ya etkisi yok).

---

## ✅ Tamamlanan (2026-04-17 / 2026-04-18 sessionlari)

### Data Layer SSL/TLS
| Servis | Port | TLS | Cert | Cred |
|--------|------|-----|------|------|
| PostgreSQL | 5432 | ✅ | SmartMessage CA | `smartmessage_dev_usr` / `lS8!i1Xd1Bu895` |
| MongoDB | 27017 | ✅ | SmartMessage CA | `odc` / `46xE+aJ(7Cl<` |
| Redis | 6379 + 6380 (TLS) | ✅ | SmartMessage CA | - / `TLZWInNxgCfhkym63d6OiJHI` |
| RabbitMQ | 5672 + 5671 (TLS) | ✅ | SmartMessage CA | `smartmessage` / `bk2ygVcQRPg69DDH` |
| **Oracle** | **1521 + 1522 (TCPS)** | **✅** | `oracle.sandbox.smp` | `system` / `DevOracle2027_safe` |
| **Kafka** | **9092 + 9093 (SSL)** | **✅** | `kafka.sandbox.smp` | - |
| **IBM MQ** | **1414 + 9443** | **✅** | `ibmmq.sandbox.smp` | `mqadmin` / `mqadmin` |
| MSSQL | 1433 (TDS-TLS) | ✅ | `encrypt_option=TRUE` | `sa` / `TestMssql2026!Str0ng` |

### Ansible Role Fix'leri (MERGED)
- **MR !4** (`fix/OK_dev-ibmmq-ansible-bugs`) — IBM MQ + Oracle clean install
- **MR !5** (`fix/OK_dev-kafka-tls-resource-tuning`) — Kafka TLS + DEV resource rebalance
- **MR !6** (`fix/OK_dev-oracle-kafka-ui-fixes`) — Oracle sqlnet.ora BEQ + handler env + configure sentinel + Kafka UI Quadlet

### Infra
- Tum DEV VM'leri vCenter'da `DEV-X-*` rename + folder move (19 + 4 ATST = 23 VM)
- 19/19 DEV VM'in OS hostname'i `dev-x-*`
- `thor` NOPASSWD:ALL + ortak ed25519 key tum 19 VM'e dagitildi
- `root` SSH login disabled (drop-in `/etc/ssh/sshd_config.d/`)
- DEV resource rebalance: RBMQ 8c/16G (up), KFKA 4c/8G (down), IBMQ 2c/4G (down)
- `.106` clone Oracle artifact + `.107` stale mqm/oracle cleanup

---

## ✅ Tamamlanan (2026-04-29 sessiyonu)

### Open-Click Tracking + Bounce Pipeline
- WSDK 404 fix (smp-helm MR !187) — SPA fallback `/wsdk/`
- DEV RabbitMQ 4.2.5 + 18 plugin (delayed_message_exchange dahil); ansible role idempotent (`new_only: true`)
- **smp-router namespace split** (smp-helm MR !188-!193 + !197 docs):
  - Yeni namespace `smp-router` (12. SMP namespace)
  - `smp-router-api` + `smp-router-ui` umbrella chart `smp-helm/smp-router/`
  - 13 ingress: dev-r.aka.sm tracking + dev-api.aka.sm /router swagger
  - KEDA ScaledObject port (Prometheus spanmetrics RED-metric triggers)
  - Eski `smp-campaignrouter-api` (smp-api'den) ve `smp-router-ui` (smp-ui'den) silindi
- **Bounce pipeline** ucta-uca dogrulandi — APGW :25/465/587 → worker NodePort 30806/30816/30815 → `xsmtplistener` `XBouncedMailHandler.SmtpMailHandler` (synthetic DSN test ile)
- **KumoMTA cluster-internal DaemonSet** (smp-helm MR !195-!196) — 3 worker'da `role=mta` label + log dir path align (`/var/log/smpmta`)

### Observability Recovery
- **Elasticsearch ES** (smp-helm MR !192-!193): 41x OOMKilled CrashLoopBackOff cozuldu
  - Heap `-Xms1g -Xmx1g` → `-Xms2g -Xmx2g`, container 2Gi → 4Gi
  - PVC 60Gi → 120Gi (Longhorn online expansion)
  - Cluster RED → YELLOW (single-node tek replica yok), %48 disk kullanimi
  - Kibana 0/1 → 1/1, xsmtplistener log akisi tekrar acik
- ILM policy 7d/7d retention (DEV/UAT ortak) yine aktif

### Cluster Bootstrap (ansible)
- `playbooks/kubernetes.yml --tags imagepull` — `gitlab-imagepull` secret yeni `smp-router` ns'e
- Worker label `smartmessage.com/role=worker` 3 worker'a re-applied (vault-raft-snapshot CronJob nodeSelector)
- Master label `smartmessage.com/role=control-plane` re-applied
- Worker label `role=mta` 3 worker'a (KumoMTA DaemonSet)
- 16 Evicted + 1 Pending pod cleanup (ES OOM-loop kaynakli zombi'ler)

### Cluster Sagligi (oturum sonu)
- 17 ArgoCD app: hepsi Synced/Healthy
- 0 Failed/Pending/Evicted pod
- 0 phantom service (`smpmta` + `smpmta-headless` artik gercek endpoint'lere sahip)
- DiskPressure / MemoryPressure / PIDPressure: hepsi False
