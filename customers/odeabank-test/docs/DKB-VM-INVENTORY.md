# Dünya Katılım Bankası — VM Inventory

**Rendered:** 2026-07-22T07:42:16Z
**Inventory:** `customers/odeabank-test/`
**Env:** `prod`
**OS:** Rocky Linux 9.7 (all nodes)

> This file is **generated** by ansible role `customer-docs`. Do not edit by hand.
> Regenerate with: `ansible-playbook -i customers/odeabank-test/data.yml -i customers/odeabank-test/apigateway.yml playbooks/docs.yml`.
> VM-level root/thor credentials live in the per-host vault-encrypted `host_vars/*.yml` files.

---

## 1. Hostname standard

```
DKB-Y-{ROLE}-NN
     |       |            |
     |       |            └─ instance index (01 — bu müşteride hepsi tek node)
     |       └─ role code (MONG, RDIS, RBMQ, MSQL, SWFS, SPRK, APGW)
     └─ DC code

NOT: KUBM/KUBW/PSQL/ETCD kodları BU MÜŞTERİDE KULLANILMIYOR — OpenShift
zaten kurulu (ansible K8s node provizyon etmiyor), PostgreSQL/etcd yok
(MSSQL kullanılıyor).
```

---

## 2. Nodes by role

Hardware columns (vCPU/RAM/Disk/OS/Kernel) populated from ansible facts gathered
by `playbooks/docs.yml` Phase 1. Unreachable hosts show `?` — re-run the
playbook after restoring SSH connectivity to fill them in.

Disk format: `<total-/-GB> / <total-data-GB>` (root `/` + `/data` if mounted).
Hosts without `/data` show just root size.


> NOT: Basic mode (tek instance, HA yok) — başlıklardaki "Sentinel"/"Cluster"
> Zurich/Albaraka'nın advanced-mode template'inden kalan genel isimler,
> DKB'de gerçek anlamda Sentinel/Cluster kurulmuyor.

### 2.4 MongoDB (1 node, tek instance — ReplicaSet yok)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dkb-y-mong-01` | `TODO_MONGO_IP` | ? | ? | ? | ? | `?` |

### 2.5 Redis (1 node, tek instance — Sentinel yok)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dkb-y-rdis-01` | `TODO_REDIS_IP` | ? | ? | ? | ? | `?` |

### 2.6 RabbitMQ (1 node, tek instance — Cluster yok)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dkb-y-rbmq-01` | `TODO_RMQ_IP` | ? | ? | ? | ? | `?` |

### 2.7 MSSQL (harici müşteri sunucusu — ansible kurmuyor)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dkb-y-msql-01` | `TODO_MSSQL_HOSTNAME_OR_IP` | — | — | — | müşteri yönetiyor | — |

### 2.8 SeaweedFS (S3) (1 node)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dkb-y-swfs-01` | `TODO_SWFS_IP` | ? | ? | ? | ? | `?` |

### 2.9 API Gateway (1 node — HA/keepalived yok)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dkb-y-apgw-01` | `TODO_APGW_IP_1` | ? | ? | ? | ? | `?` |

### 2.10 Spark (1 node)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dkb-y-sprk-01` | `TODO_SPARK_IP` | ? | ? | ? | ? | `?` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| SmartMessage-yönetimli VM (unique) | 6 (Mongo, Redis, RabbitMQ, SeaweedFS, Spark, APGW) |
| Kubernetes nodes | 0 — OpenShift müşteri tarafından sağlanıyor/yönetiliyor |
| Harici müşteri sunucusu (referans) | 1 (MSSQL) |
| Data-layer VMs (Mongo/Redis/RabbitMQ) | 3 |

---

## 4. Cluster / Erişim

- **K8s distribution:** OpenShift (müşteri tarafından hazır teslim edildi — kube-vip/Control-plane VIP kavramı bu müşteride yok)
- **Cluster name (ansible customer code):** `dkb`

---

## 5. Host Exporters (Prometheus scrape targets)

Host-side Prometheus exporters installed by sm.ansible. In-cluster Prometheus scrape config in smp-helm `customers/dkb/values/kube-prometheus.yaml` (`additionalScrapeConfigs`).

| Host group | Exporter | Port | Ansible role |
|---|---|---|---|
| All VMs | node_exporter | 9100 | `node-exporter` |
| MongoDB | mongodb_exporter | 9216 | `mongodb-exporter` |
| Redis | redis_exporter | 9121 | `redis-exporter` |
| RabbitMQ | rabbitmq_prometheus plugin | 15692 | `rabbitmq-exporter` |
| MSSQL | mssql_exporter | TODO | `mssql-exporter` (harici sunucu — erişim/firewall teyit edilmeli) |
| Nginx (APGW) | nginx stub_status + exporter | 9113 | `nginx` |
| SeaweedFS | master/volume/filer/s3 `-metricsPort` | 9321–9324 | `seaweedfs` |

(Etcd/PostgreSQL/Patroni satırları kaldırıldı — DKB'de bu servisler yok.
Spark için ayrı bir exporter role'ü bu repoda tanımlı değil, gerekiyorsa
netleştirilmeli.)
