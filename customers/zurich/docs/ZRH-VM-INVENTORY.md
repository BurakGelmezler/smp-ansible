# Zurich — VM Inventory

**Rendered:** 2026-06-15T00:00:00Z (hand-updated)
**Inventory:** `customers/zurich/`
**Env:** `prod`
**OS:** Rocky Linux 9.8 (all nodes)

> **2026-06-15 OS upgrade:** Tüm node'lar Rocky 9.7 → **9.8** (kernel `5.14.0-687.15.1.el9_8`), K8s RKE2 v1.35.4+rke2r1 → **v1.35.5+rke2r2** (dnf update + reboot, failover-safe). Elle güncellendi — kanonik tazeleme: `playbooks/docs.yml`.

> This file is **generated** by ansible role `customer-docs`. Do not edit by hand.
> Regenerate with: `ansible-playbook -i customers/zurich/k8s.yml playbooks/docs.yml`.
> VM-level root/thor credentials live in the per-host vault-encrypted `host_vars/*.yml` files.

---

## 1. Hostname standard

```
ZUR-Y-{ROLE}-NN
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
| `zrh-y-kubm-01` | `192.168.74.40` | 8 | 23.2 GB | 32G / 80G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-kubm-02` | `192.168.74.16` | 8 | 23.2 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-kubm-03` | `192.168.74.41` | 8 | 23.2 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.2 Kubernetes Workers (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-kubw-01` | `192.168.74.17` | 32 | 109.6 GB | 36G / 983G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-kubw-02` | `192.168.74.18` | 32 | 109.6 GB | 36G / 983G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-kubw-03` | `192.168.74.19` | 32 | 109.6 GB | 36G / 983G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.3 PostgreSQL (Patroni) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-psql-01` | `192.168.74.20` | 16 | 62.3 GB | 36G / 983G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-psql-02` | `192.168.74.21` | 16 | 62.3 GB | 36G / 983G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-psql-03` | `192.168.74.22` | 16 | 62.3 GB | 36G / 983G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.4 MongoDB (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-mong-01` | `192.168.74.23` | 16 | 46.8 GB | 36G / 195G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-mong-02` | `192.168.74.24` | 16 | 46.8 GB | 36G / 195G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-mong-03` | `192.168.74.25` | 16 | 46.8 GB | 36G / 195G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.5 Redis Sentinel (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-rdis-01` | `192.168.74.26` | 8 | 31.1 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-rdis-02` | `192.168.74.27` | 8 | 31.1 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-rdis-03` | `192.168.74.28` | 8 | 31.1 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.6 RabbitMQ Cluster (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-rbmq-01` | `192.168.74.29` | 8 | 23.2 GB | 36G / 195G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-rbmq-02` | `192.168.74.30` | 8 | 23.2 GB | 36G / 195G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-rbmq-03` | `192.168.74.31` | 8 | 23.2 GB | 36G / 195G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.7 etcd (Patroni DCS) (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-etcd-01` | `192.168.74.32` | 2 | 3.6 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-etcd-02` | `192.168.74.33` | 2 | 3.6 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-etcd-03` | `192.168.74.34` | 2 | 3.6 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.8 SeaweedFS (S3) (1 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-swfs-01` | `192.168.74.37` | 2 | 7.5 GB | 36G / 195G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.9 API Gateway (DMZ) (2 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `zrh-y-apgw-01` | `10.12.9.10` | 2 | 7.5 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `zrh-y-apgw-02` | `10.12.9.11` | 2 | 7.5 GB | 36G / 97G (mnt/data) | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 24 |
| Kubernetes nodes | 6 |
| Data-layer VMs | 15 |

---

## 4. Control-plane VIP

- **kube-vip:** `192.168.74.50` (interface: `ens33`)
- **Cluster name:** `zurich`

---

## 5. Host Exporters (Prometheus scrape targets)

Host-side Prometheus exporters installed by sm.ansible. In-cluster Prometheus scrape config in smp-helm `customers/zurich/values/kube-prometheus.yaml` (`additionalScrapeConfigs`).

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
