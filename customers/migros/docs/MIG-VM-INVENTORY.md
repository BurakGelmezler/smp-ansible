# Migros — VM Inventory

**Rendered:** 2026-06-30T18:19:23Z
**Inventory:** `customers/migros/`
**Env:** `prod`
**OS:** SMP-yönetimli VM'ler → RHEL 9.4 EUS (openssl 3.0.7). Data-layer VM'leri müşteri-yönetimli (OS müşteride). _(Üstteki "Rocky Linux 9.7" template default'u Migros için geçerli DEĞİL.)_

> This file is **generated** by ansible role `customer-docs`. Do not edit by hand.
> Regenerate with: `ansible-playbook -i customers/migros/k8s.yml playbooks/docs.yml`.
> VM-level root/thor credentials live in the per-host vault-encrypted `host_vars/*.yml` files.

---

## 0. Migros LIVE durumu (Azure AKS) — manuel ek

> ⚠ Aşağıdaki tablolar generic (RKE2/Rocky-Linux) template'ten üretilir ve Migros'a
> özel gerçeği TAM yansıtmaz. Migros LIVE özeti (data.yml'deki yorumla senkron):

- **Deployment CANLI** — Migros SMP **2.14.6** Azure AKS (managed K8s) üzerinde çalışıyor; login ÇALIŞIYOR, admin hesabında 19 modülün tümü açık.
- **Cluster:** `aks-smart-message-prod-001` (Azure AKS managed). Pod net `10.244.x`; internal ingress LB **`10.33.45.11`**; worker IP'leri `10.33.45.7 / .9 / .10 / .12`. _(K8s node'ları AKS-managed olduğundan aşağıdaki "Kubernetes nodes = 0" template-default'u beklenendir; SMP K8s'i kurmaz.)_
- **Data-layer (müşteri-yönetimli, on-prem):** Redis Sentinel 8.8.0 (10.34.9.203-205), RabbitMQ 4.3.2+Khepri (10.34.9.200-202), MongoDB RS 8.0.12 (10.34.9.206-208), Oracle 19.26 RAC (`dbosmartmessage01.migros.local:1521` SERVICE_NAME=SMS, DBA-yönetimli). SMP bunları KURMAZ (app'ler wire-uyumlu).
- **Public hostname'ler:** `smp-api` / `smp-app` / `smp-r` / `smp-cdn`.migrosduyuru.com.
- **[BEKLEMEDE / TBD] nginx API Gateway** — **Azure'a taşınıyor**: Migros yeni Azure VM'leri sağlayacak, nginx yeniden kurulacak → VM IP/host = **Azure'dan sağlanacak (TBD)**. ⚠ keepalived/VRRP Azure'da ÇALIŞMAZ → HA = **Azure Standard Load Balancer (L4 passthrough)**.
- **[BEKLEMEDE] SeaweedFS (object storage / S3)** — henüz kurulmadı (cluster içinde çalışır, SMP kurar). Aşağıdaki "SeaweedFS" exporter satırı kuruluma kadar geçerli değildir.
- **[BEKLEMEDE] Spark (datapipelines)** — sonra gelecek (cluster içinde çalışır, SMP kurar).

---

## 1. Hostname standard

```
MIG-Y-{ROLE}-NN
     |       |            |
     |       |            └─ instance index (01, 02, 03, …)
     |       └─ role code (KUBM, KUBW, PSQL, MONG, RDIS, RBMQ, ETCD, SWFS, …)
     └─ DC code
```

---

## 2. Nodes by role

Hardware columns (vCPU/RAM/Disk/OS/Kernel) populated from ansible facts gathered
by `playbooks/docs.yml` Phase 1. Unreachable hosts show `?` — re-run the
playbook after restoring SSH connectivity to fill them in.

Disk format: `<total-/-GB> / <total-data-GB>` (root `/` + `/data` if mounted).
Hosts without `/data` show just root size.


### 2.4 MongoDB (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-m-mong-01` | `10.34.9.206` | ? | ? | ? | ? | `?` |
| `prd-m-mong-02` | `10.34.9.207` | ? | ? | ? | ? | `?` |
| `prd-m-mong-03` | `10.34.9.208` | ? | ? | ? | ? | `?` |

### 2.5 Redis Sentinel (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-m-rdis-01` | `10.34.9.203` | ? | ? | ? | ? | `?` |
| `prd-m-rdis-02` | `10.34.9.204` | ? | ? | ? | ? | `?` |
| `prd-m-rdis-03` | `10.34.9.205` | ? | ? | ? | ? | `?` |

### 2.6 RabbitMQ Cluster (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-m-rbmq-01` | `10.34.9.200` | ? | ? | ? | ? | `?` |
| `prd-m-rbmq-02` | `10.34.9.201` | ? | ? | ? | ? | `?` |
| `prd-m-rbmq-03` | `10.34.9.202` | ? | ? | ? | ? | `?` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 9 |
| Kubernetes nodes | 0 |
| Data-layer VMs | 9 |

---

## 4. Control-plane VIP

- **kube-vip:** `?` (interface: `ens33`)
- **Cluster name:** `migros`

---

## 5. Host Exporters (Prometheus scrape targets)

Host-side Prometheus exporters installed by sm.ansible. In-cluster Prometheus scrape config in smp-helm `customers/migros/values/kube-prometheus.yaml` (`additionalScrapeConfigs`).

| Host group | Exporter | Port | Ansible role |
|---|---|---|---|
| All VMs | node_exporter | 9100 | `node-exporter` |
| Etcd | etcd built-in `/metrics` | 2379 | `etcd` |
| PostgreSQL | postgres_exporter | 9187 | `postgres-exporter` |
| PostgreSQL (Patroni) | Patroni built-in `/metrics` | 8008 | `postgresql` |
| MongoDB | mongodb_exporter | 9216 | `mongodb-exporter` |
| Redis | redis_exporter | 9121 | `redis-exporter` |
| RabbitMQ | rabbitmq_prometheus plugin | 15692 | `rabbitmq-exporter` |
| Nginx (APGW) | nginx stub_status + exporter | 9113 | `nginx` |
| SeaweedFS | master/volume/filer/s3 `-metricsPort` | 9321–9324 | `seaweedfs` |
