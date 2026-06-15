# DEV — VM Inventory

**Rendered:** 2026-06-15T00:00:00Z (hand-updated)
**Inventory:** `customers/dev/`
**Env:** `dev`
**OS:** Rocky Linux 9.8 (all nodes)

> **2026-06-15 OS upgrade:** Tüm node'lar Rocky 9.7 → **9.8** (kernel `5.14.0-687.15.1.el9_8`), K8s RKE2 v1.35.4+rke2r1 → **v1.35.5+rke2r2** (dnf update + reboot, failover-safe). Elle güncellendi — kanonik tazeleme: `playbooks/docs.yml`.

> This file is **generated** by ansible role `customer-docs`. Do not edit by hand.
> Regenerate with: `ansible-playbook -i customers/dev/k8s.yml playbooks/docs.yml`.
> VM-level root/thor credentials live in the per-host vault-encrypted `host_vars/*.yml` files.

---

## 1. Hostname standard

```
DEV-Y-{ROLE}-NN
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


### 2.1 Kubernetes Control Plane (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-kubm-01` | `10.111.46.60` | 4 | 15.4 GB | 69G / 100G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.2 Kubernetes Workers (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-kubw-01` | `10.111.46.61` | 32 | 62.3 GB | 99G / 600G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `dev-x-kubw-02` | `10.111.46.62` | 32 | 62.3 GB | 99G / 600G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `dev-x-kubw-03` | `10.111.46.63` | 32 | 62.3 GB | 99G / 600G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.3 PostgreSQL (Patroni) (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-psql-01` | `10.111.46.105` | 2 | 7.5 GB | 88G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.4 MongoDB (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-mong-01` | `10.111.46.101` | 8 | 16 GB | 88G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.5 Redis Sentinel (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-rdis-01` | `10.111.46.102` | 16 | 31.1 GB | 88G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.6 RabbitMQ Cluster (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-rbmq-01` | `10.111.46.103` | 8 | 15.3 GB | 88G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.8 SeaweedFS (S3) (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-swfs-01` | `10.111.46.120` | 4 | 7.5 GB | 61G / 98G (data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.9 API Gateway (DMZ) (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `dev-x-apgw-01` | `10.111.68.82` | ? | ? | ? | ? | `?` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 10 |
| Kubernetes nodes | 4 |
| Data-layer VMs | 4 |

---

## 4. Control-plane VIP

- **kube-vip:** `?` (interface: `ens33`)
- **Cluster name:** `dev`

---

## 5. Host Exporters (Prometheus scrape targets)

Host-side Prometheus exporters installed by sm.ansible. In-cluster Prometheus scrape config in smp-helm `customers/dev/values/kube-prometheus.yaml` (`additionalScrapeConfigs`).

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
