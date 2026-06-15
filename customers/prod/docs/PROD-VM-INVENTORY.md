# PROD — VM Inventory

**Rendered:** 2026-06-15T00:00:00Z (hand-updated)
**Inventory:** `customers/smartmessage/`
**Env:** `prod`
**OS:** Rocky Linux **9.8** (K8s masters/workers + apgw) / **9.7** (data-layer — pending)

> **2026-06-15 OS upgrade (PARTIAL):** K8s (kubm×3, kubw×5) + apgw → Rocky **9.8** (kernel `5.14.0-687.15.1.el9_8`), RKE2 → **v1.35.5+rke2r2**. Data-layer (psql/mong/rbmq/rdis/swfs/etcd/hapr/sprk) hâlâ **9.7** — prod-thor key çözülünce yapılacak. Elle güncellendi; kanonik tazeleme: `playbooks/docs.yml`.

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
| `prd-y-kubm-01` | `10.51.165.161` | 4 | 15.4 GB | 48G / 98G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-kubm-02` | `10.51.165.162` | 4 | 15.4 GB | 48G / 98G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-kubm-03` | `10.51.165.168` | 4 | 15.4 GB | 48G / 98G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.2 Kubernetes Workers (5 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-kubw-01` | `10.51.165.163` | 16 | 62.4 GB | 48G / 492G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-kubw-02` | `10.51.165.164` | 16 | 62.4 GB | 48G / 492G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-kubw-03` | `10.51.165.165` | 16 | 62.4 GB | 48G / 492G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-kubw-04` | `10.51.165.166` | 16 | 62.3 GB | 47G / 491G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-kubw-05` | `10.51.165.169` | 16 | 62.3 GB | 48G / 492G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.3 PostgreSQL (Patroni) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-psql-01` | `10.51.165.177` | ? | ? | ? | ? | `?` |
| `prd-y-psql-02` | `10.51.165.178` | ? | ? | ? | ? | `?` |
| `prd-y-psql-03` | `10.51.165.179` | ? | ? | ? | ? | `?` |

### 2.4 MongoDB (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-mong-01` | `10.51.165.122` | ? | ? | ? | ? | `?` |
| `prd-y-mong-02` | `10.51.165.123` | ? | ? | ? | ? | `?` |
| `prd-y-mong-03` | `10.51.165.124` | ? | ? | ? | ? | `?` |

### 2.5 Redis Sentinel (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-rdis-01` | `10.51.165.174` | ? | ? | ? | ? | `?` |
| `prd-y-rdis-02` | `10.51.165.175` | ? | ? | ? | ? | `?` |
| `prd-y-rdis-03` | `10.51.165.176` | ? | ? | ? | ? | `?` |

### 2.6 RabbitMQ Cluster (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-rbmq-01` | `10.51.165.202` | ? | ? | ? | ? | `?` |
| `prd-y-rbmq-02` | `10.51.165.203` | ? | ? | ? | ? | `?` |
| `prd-y-rbmq-03` | `10.51.165.204` | ? | ? | ? | ? | `?` |

### 2.8 SeaweedFS (S3) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-swfs-01` | `10.51.165.184` | 4 | 7.5 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |
| `prd-y-swfs-02` | `10.51.165.185` | 4 | 7.5 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |
| `prd-y-swfs-03` | `10.51.165.186` | 4 | 7.5 GB | 48G / 98G (mnt/data) | Rocky 9.7 | `5.14.0-611.54.1.el9_7.x86_64` |

### 2.9 API Gateway (DMZ) (2 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-y-apgw-01` | `10.135.9.50` | 2 | 3.6 GB | 96G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-y-apgw-02` | `10.135.9.51` | 2 | 3.6 GB | 96G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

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
| PostgreSQL | postgres_exporter | 9187 | `postgres-exporter` |
| PostgreSQL (Patroni) | Patroni built-in `/metrics` | 8008 | `postgresql` |
| MongoDB | mongodb_exporter | 9216 | `mongodb-exporter` |
| Redis | redis_exporter | 9121 | `redis-exporter` |
| RabbitMQ | rabbitmq_prometheus plugin | 15692 | `rabbitmq-exporter` |
| Nginx (APGW) | nginx stub_status + exporter | 9113 | `nginx` |
| SeaweedFS | master/volume/filer/s3 `-metricsPort` | 9321–9324 | `seaweedfs` |
