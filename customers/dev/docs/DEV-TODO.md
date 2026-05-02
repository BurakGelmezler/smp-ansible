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
| PostgreSQL | 5432 | ✅ | SmartMessage CA | `odc` / `lS8!i1Xd1Bu895` |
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

---

## 2026-05-02 - Observability Dashboard Refactor (devam ediyor)

### TAMAMLANDI
- ES default 1-node → 3-node combined-role (smp-helm !238)
- elasticsearchSingleNode kompletely kaldırıldı (smp-helm !243)
- OTel chart-içine taşındı (smp-helm !240/!244 — values-dev.yaml override silindi)
- UAT 5 observability Argo app eklendi (smp-helm !242)
- ZRH/PROD `elasticsearchSingleNode.enabled: true` kaldırıldı (HA sabote ediyordu)
- MTA dashboard chart-içine alındı (smp-helm !245)
- 14 dashboard tags standardize → `[SmartMessage, <component>]` (smp-helm !245)
- APGW keepalived cleanup phase nginx_ha_enabled:false ortamlar için (smp-ansible !132)
- DEV NFS-CSI tamamen kaldırıldı (helm release + 5 PV + StorageClass + DaemonSet)

### DEFERRED (yapılacak — chart sync + metric refactor)

#### A) Orphan CM cleanup
3 manuel-oluşturulan ConfigMap chart-managed değil:
```
grafana-dashboard-etcd-cluster              # silinecek (chart birleşik patroni-postgresql-etcd kullanır)
grafana-dashboard-postgresql-database       # silinecek (chart birleşik patroni-postgresql-etcd)
smpmta-grafana-dashboard                    # silinecek (chart smp-mta var artık)
```
ArgoCD smp-observability sync sonrası kubectl delete (Argo app prune flag false bunlar için).

#### B) Dashboard metric query refactor (KRİTİK — "no data" çoğu panelde)
Tüm 27 Prometheus exporter target ✅ UP, scrape başarılı. SORUN: dashboard JSON'larındaki query expression'ları exporter'ın **gerçek metric isimleri**yle uyuşmuyor.

| Dashboard | Sorun | Önerilen fix |
|-----------|-------|--------------|
| **PostgreSQL** | "her şey no data" — pg_up=1 sample ama dashboard postgresql_*/pg_stat_* kullanıyor | Grafana.com ID **9628** (postgres-exporter resmi) ile değiştir |
| **MongoDB** | RS members, oplog window no-data (DEV standalone, RS panel'leri görünür) | DEV mode için RS panel'leri conditional hide; Grafana.com ID **17320** swap |
| **Redis** | Mostly OK | redis_up=2 sample ✅ — eğer no-data varsa ID **11835** |
| **RabbitMQ** | rabbitmq_up=0 sample (exporter pattern farklı) | Grafana.com ID **10991** swap |
| **Kafka** | kafka_brokers=0 sample (JMX exporter pattern) | Grafana.com ID **7589** swap |
| **Oracle** | db time, wait class time, sga total bytes no-data | Grafana.com ID **14908** swap |
| **MSSQL** | mssql_up=0 sample | Grafana.com ID **13230** swap |
| **ClickHouse** | clickhouse_up=0 sample | Grafana.com ID **14192** swap |
| **IBMMQ** | ibm_mq_qmgr_status=0 sample | mq-exporter pattern keşfet |
| **Nginx APGW** | nginx_up=1 sample ✅ ama "status DOWN" | nginx-exporter dashboard query revize; Grafana.com ID **12708** |
| **Dragonfly** | "Mem Defrag Ratio" no-data | redis-exporter compatible — `redis_*` metric kullan; defrag spesifik metric yoksa panel kaldır |
| **Etcd** | peer-traffic in/out + db-size no-data (zaten patroni-postgresql-etcd birleşik içinde) | rke2-builtin etcd metric'leri — `etcd_network_peer_*`, `etcd_mvcc_db_total_size_in_bytes` |
| **Spark** | "her şey no-data" | spark-master + spark-worker JMX target up — metric pattern keşfi gerek |
| **MTA** | "çok no-data" | KumoMTA exporter metric prefix'i: kumo_/kumomta_ vs smtp_kumo_listener_up — keşif gerek |

#### C) Data Layer Overview eksik component'lar
Mevcut 7 row: PostgreSQL/MongoDB/Redis/RabbitMQ/Etcd/SeaweedFS/Nginx
Eksik 8 row eklenecek: **MSSQL, Kafka, Oracle, ClickHouse, Dragonfly, IBMMQ, Spark, MTA**
Her component için 2-3 panel: Up/Down (stat), Connection count (timeseries), Operation rate (timeseries).

#### D) MongoDB RS conditional render
DEV `deployment_mode: basic` (standalone), UAT/ZRH/PROD `advanced` (RS).
DEV'de RS panel'leri "no data" gösterip kafa karıştırıyor.
Çözüm: chart values'a `mongoRsMode: false/true` flag → smp-mongodb.json içinde RS row'unu Helm-template ile conditional render.

#### E) Vault-agent restart UAT/ZRH/PROD (yapılmadı)
DEV vault-agent rerun yapıldı (smp/data/certificates/apgw_tls hierarchical path). UAT/ZRH/PROD APGW playbook re-run edildi — vault-agent yeni path okuyor (4-env cert parity ✅).

