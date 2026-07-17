# Migros — VM Inventory

**Rendered:** 2026-06-30 (üretim) · **Manuel güncelleme:** 2026-07-16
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

- **Deployment CANLI** — Migros SMP **2.15.1** Azure AKS (managed K8s) üzerinde çalışıyor; login ÇALIŞIYOR, admin hesabında 19 modülün tümü açık.
- **Cluster:** `aks-smart-message-prod-001` (Azure AKS managed). Pod net `10.244.x`; internal ingress LB **`10.33.45.11`**; worker IP'leri `10.33.45.7 / .9 / .10 / .12`. _(K8s node'ları AKS-managed olduğundan aşağıdaki "Kubernetes nodes = 0" template-default'u beklenendir; SMP K8s'i kurmaz.)_
- **Data-layer (müşteri-yönetimli, on-prem):** Redis Sentinel 8.8.0 (10.34.9.203-205), RabbitMQ 4.3.2+Khepri (10.34.9.200-202), MongoDB RS 8.0.12 (10.34.9.206-208), Oracle 19.26 RAC (`dbosmartmessage01.migros.local:1521` SERVICE_NAME=SMS, DBA-yönetimli). SMP bunları KURMAZ (app'ler wire-uyumlu).
- **Public hostname'ler:** `smp-api` / `smp-app` / `smp-r` / `smp-cdn`.migrosduyuru.com.
- **nginx API Gateway — KURULDU (Azure):** 2 VM `MIAZRSMP01` **10.33.44.10** + `MIAZRSMP02` **10.33.44.11** (fail2ban + brotli + exporter). HA = **Azure Standard LB (L4)** — keepalived/VRRP Azure'da çalışmaz. _Kalan (müşteri): LB önüne static public IP + public DNS (bkz. MIG-MUSTERI-AKSIYONLARI B1/B2)._
- **SeaweedFS (object storage / S3) — KURULDU:** dedicated VM `prd-m-swfs-01` **10.34.9.119** (miatssmc01); S3 8333 / filer 8888 / master 9333; creds Vault `smp/data_layer/s3_default`. Bucket'lar: smp-content / etcd-snapshots / longhorn-backup / vault-snapshots.
- **Spark / CDP Datapipelines — KURULDU + CANLI (2026-07-15):** dedicated VM `prd-m-sprk-01` **10.34.9.120** (miatssmc02); master 7077 + worker + history. **39 CDP CronJob aktif** (k8s ssh-trigger → VM systemd). Bkz. MIG-ACCESS §CDP.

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

### 2.7 SeaweedFS (1 node — SMP-yönetimli)

| Hostname | IP | Rol | OS |
|----------|----|-----|----|
| `prd-m-swfs-01` (miatssmc01) | `10.34.9.119` | S3/filer/master/volume | RHEL 9.x |

### 2.8 Spark / CDP (1 node — SMP-yönetimli)

| Hostname | IP | Rol | OS |
|----------|----|-----|----|
| `prd-m-sprk-01` (miatssmc02) | `10.34.9.120` | master + worker + history; CDP job runner | RHEL 9.x |

### 2.9 nginx API Gateway (2 node — SMP-yönetimli, Azure)

| Hostname | IP | Rol | OS |
|----------|----|-----|----|
| `MIAZRSMP01` | `10.33.44.10` | nginx APGW (primary) | RHEL 9.x |
| `MIAZRSMP02` | `10.33.44.11` | nginx APGW (secondary) | RHEL 9.x |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total SMP-görünür VM (unique) | 13 |
| Kubernetes nodes | 0 (Azure AKS-managed) |
| Data-layer VM (müşteri-yönetimli: Mongo3+Redis3+RabbitMQ3) | 9 |
| SMP-yönetimli VM (SeaweedFS1 + Spark1 + nginx-APGW2) | 4 |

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
