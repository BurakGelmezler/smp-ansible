# PROD — VM Inventory

**Rendered:** 2026-05-16T09:30:24Z
**Inventory:** `customers/smartmessage/`
**Env:** `prod`
**OS:** Rocky Linux 9.7 (all nodes)

> This file is **generated** by ansible role `customer-docs`. Do not edit by hand.
> Regenerate with: `ansible-playbook -i customers/smartmessage/k8s.yml playbooks/docs.yml`.
> VM-level root/thor credentials live in the per-host vault-encrypted `host_vars/*.yml` files.

---

## 1. Hostname standard

```
SMA-Y-{ROLE}-NN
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


### 2.1 Kubernetes Control Plane (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-kubm-01` | `10.51.165.161` | 4 | 15.4 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |
| `prd-y-kubm-02` | `10.51.165.162` | 4 | 15.4 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |
| `prd-y-kubm-03` | `10.51.165.168` | 4 | 15.4 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |

### 2.2 Kubernetes Workers (5 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-kubw-06` | `10.51.165.231` | 16 | 62.4 GB | 80G / 1000G NVMe (mnt/data) | Rocky 9.8 | `5.14.0-687.26.1.el9_8.x86_64` |
| `prd-y-kubw-07` | `10.51.165.232` | 16 | 62.4 GB | 80G / 1000G NVMe (mnt/data) | Rocky 9.8 | `5.14.0-687.26.1.el9_8.x86_64` |
| `prd-y-kubw-08` | `10.51.165.233` | 16 | 62.4 GB | 80G / 1000G NVMe (mnt/data) | Rocky 9.8 | `5.14.0-687.26.1.el9_8.x86_64` |
| `prd-y-kubw-09` | `10.51.165.234` | 16 | 62.4 GB | 80G / 1000G NVMe (mnt/data) | Rocky 9.8 | `5.14.0-687.26.1.el9_8.x86_64` |
| `prd-y-kubw-10` | `10.51.165.235` | 16 | 62.4 GB | 80G / 1000G NVMe (mnt/data) | Rocky 9.8 | `5.14.0-687.26.1.el9_8.x86_64` |

### 2.3 PostgreSQL (Patroni) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-psql-01` | `10.51.165.211` | 16 | 93 GB | 526G / 3030G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-psql-02` | `10.51.165.212` | 16 | 93 GB | 526G / 3028G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-psql-03` | `10.51.165.213` | 16 | 93 GB | 553G / 3079G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

> PG14→18 blue/green geçişi (2026-06-29): eski Patroni cluster `LSAPP-BLTPGR-01/02/03` (`10.51.165.177/178/179`, PG14) emekliye ayrıldı; yeni cluster `.211/.212/.213` (PG18, prd-y-psql). Patroni rolleri dinamiktir (DCS: etcd 2.7).

### 2.4 MongoDB (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-mong-04` | `10.51.165.223` | ? | ? | ? | ? | `?` |
| `prd-y-mong-05` | `10.51.165.224` | ? | ? | ? | ? | `?` |
| `prd-y-mong-06` | `10.51.165.225` | ? | ? | ? | ? | `?` |

### 2.5 Redis Sentinel (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-rdis-04` | `10.51.165.217` | ? | ? | ? | ? | `?` |
| `prd-y-rdis-05` | `10.51.165.218` | ? | ? | ? | ? | `?` |
| `prd-y-rdis-06` | `10.51.165.219` | ? | ? | ? | ? | `?` |

### 2.6 RabbitMQ Cluster (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-rbmq-04` | `10.51.165.220` | ? | ? | ? | ? | `?` |
| `prd-y-rbmq-05` | `10.51.165.221` | ? | ? | ? | ? | `?` |
| `prd-y-rbmq-06` | `10.51.165.222` | ? | ? | ? | ? | `?` |

### 2.7 etcd (Patroni DCS) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-etcd-01` | `10.51.165.214` | 2 | 3 GB | 1G / 98G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-etcd-02` | `10.51.165.215` | 2 | 3 GB | 1G / 98G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-etcd-03` | `10.51.165.216` | 2 | 3 GB | 1G / 98G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.8 SeaweedFS (S3) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-swfs-01` | `10.51.165.184` | 4 | 7.5 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |
| `prd-y-swfs-02` | `10.51.165.185` | 4 | 7.5 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |
| `prd-y-swfs-03` | `10.51.165.186` | 4 | 7.5 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |

### 2.9 API Gateway (DMZ) (2 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-apgw-01` | `10.135.9.50` | 2 | 3.6 GB | 96G | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |
| `prd-y-apgw-02` | `10.135.9.51` | 2 | 3.6 GB | 96G | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 25 |
| Kubernetes nodes | 8 |
| Data-layer VMs | 12 |

---

## 4. Control-plane VIP

- **kube-vip:** `10.51.165.160` (interface: `ens192`)
- **Cluster name:** `smartmessage`

---

## 5. Host Exporters (Prometheus scrape targets)

Host-side Prometheus exporters installed by sm.ansible. In-cluster Prometheus scrape config in smp-helm `customers/smartmessage/values/kube-prometheus.yaml` (`additionalScrapeConfigs`).

| Host group | Exporter | Port | Ansible role |
|---|---|---|---|
| All VMs | node_exporter | 9100 | `node-exporter` |
| Etcd | etcd built-in `/metrics` | 2379 | `etcd` |
| PostgreSQL | postgres_exporter | 9110 | `postgres-exporter` |
| PostgreSQL (Patroni) | Patroni built-in `/metrics` | 8008 | `postgresql` |
| MongoDB | mongodb_exporter | 9216 | `mongodb-exporter` |
| Redis | redis_exporter | 9121 | `redis-exporter` |
| RabbitMQ | rabbitmq_prometheus plugin | 15692 | `rabbitmq-exporter` |
| Nginx (APGW) | nginx stub_status + exporter | 9113 | `nginx` |
| SeaweedFS | master/volume/filer/s3 `-metricsPort` | 9321–9324 | `seaweedfs` |
