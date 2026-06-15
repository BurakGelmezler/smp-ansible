# UAT — VM Inventory

**Rendered:** 2026-06-15T00:00:00Z (hand-updated)
**Inventory:** `customers/uat/`
**Env:** `uat`
**OS:** Rocky Linux 9.8 (all nodes)

> **2026-06-15 OS upgrade:** Tüm node'lar Rocky 9.7 → **9.8** (kernel `5.14.0-687.15.1.el9_8`), K8s RKE2 v1.35.4+rke2r1 → **v1.35.5+rke2r2** (dnf update + reboot, failover-safe). Elle güncellendi — kanonik tazeleme: `playbooks/docs.yml`.

> This file is **generated** by ansible role `customer-docs`. Do not edit by hand.
> Regenerate with: `ansible-playbook -i customers/uat/k8s.yml playbooks/docs.yml`.
> VM-level root/thor credentials live in the per-host vault-encrypted `host_vars/*.yml` files.

---

## 1. Hostname standard

```
UAT-Y-{ROLE}-NN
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
| `uat-x-kubm-01` | `10.111.109.11` | 8 | 15.3 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-kubm-02` | `10.111.109.12` | 8 | 15.3 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-kubm-03` | `10.111.109.13` | 8 | 15.3 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.2 Kubernetes Workers (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-kubw-01` | `10.111.109.14` | 16 | 62.3 GB | 45G / 482G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-kubw-02` | `10.111.109.15` | 16 | 62.3 GB | 45G / 482G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-kubw-03` | `10.111.109.16` | 16 | 62.3 GB | 45G / 482G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.3 PostgreSQL (Patroni) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-psql-01` | `10.111.109.24` | 16 | 93.8 GB | 42G / 466G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-psql-02` | `10.111.109.25` | 16 | 93.8 GB | 42G / 466G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-psql-03` | `10.111.109.26` | 16 | 93.8 GB | 42G / 466G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.4 MongoDB (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-mong-01` | `10.111.109.21` | 16 | 93.8 GB | 42G / 466G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-mong-02` | `10.111.109.22` | 16 | 93.8 GB | 42G / 466G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-mong-03` | `10.111.109.23` | 16 | 93.8 GB | 42G / 466G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.5 Redis Sentinel (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-rdis-01` | `10.111.109.27` | 8 | 15.3 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-rdis-02` | `10.111.109.28` | 8 | 15.3 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-rdis-03` | `10.111.109.29` | 8 | 15.3 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.6 RabbitMQ Cluster (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-rbmq-01` | `10.111.109.30` | 8 | 31.1 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-rbmq-02` | `10.111.109.31` | 8 | 31.1 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-rbmq-03` | `10.111.109.32` | 8 | 31.1 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.7 etcd (Patroni DCS) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-etcd-01` | `10.111.109.18` | 4 | 15.3 GB | 85G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-etcd-02` | `10.111.109.19` | 4 | 15.3 GB | 85G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-etcd-03` | `10.111.109.20` | 4 | 15.3 GB | 85G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.8 SeaweedFS (S3) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-swfs-01` | `10.111.109.33` | 2 | 3.6 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-swfs-02` | `10.111.109.34` | 2 | 3.6 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `uat-x-swfs-03` | `10.111.109.35` | 2 | 3.6 GB | 45G / 88G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.9 API Gateway (DMZ) (2 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `uat-x-apgw-01` | `10.111.68.83` | ? | ? | ? | ? | `?` |
| `uat-x-apgw-02` | `10.111.68.84` | ? | ? | ? | ? | `?` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 26 |
| Kubernetes nodes | 6 |
| Data-layer VMs | 15 |

---

## 4. Control-plane VIP

- **kube-vip:** `10.111.109.10` (interface: `ens192`)
- **Cluster name:** `uat`

---

## 5. Host Exporters (Prometheus scrape targets)

Host-side Prometheus exporters installed by sm.ansible. In-cluster Prometheus scrape config in smp-helm `customers/uat/values/kube-prometheus.yaml` (`additionalScrapeConfigs`).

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
