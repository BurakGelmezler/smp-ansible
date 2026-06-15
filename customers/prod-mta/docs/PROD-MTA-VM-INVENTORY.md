# PROD MTA — VM Inventory

**Rendered:** 2026-06-15T00:00:00Z (hand-updated)
**Inventory:** `customers/smartmessage/`
**Env:** `prod-mta`
**OS:** Rocky Linux 9.8 (all nodes)

> **2026-06-15 OS upgrade:** Tüm node'lar Rocky 9.7 → **9.8** (kernel `5.14.0-687.15.1.el9_8`), K8s RKE2 v1.35.4+rke2r1 → **v1.35.5+rke2r2** (dnf update + reboot, failover-safe). Elle güncellendi — kanonik tazeleme: `playbooks/docs.yml`.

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
| `prd-x-kubm-01` | `10.111.73.70` | 4 | 7.5 GB | 84G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-x-kubm-02` | `10.111.73.69` | 4 | 7.5 GB | 84G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-x-kubm-03` | `10.111.73.76` | 4 | 7.5 GB | 85G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

### 2.2 Kubernetes Workers (5 nodes)

| Hostname | IP | vCPU | RAM | Disk | OS | Kernel |
|----------|----|------|-----|------|----|--------|
| `prd-x-kubw-01` | `10.111.73.71` | 8 | 31.1 GB | 84G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-x-kubw-02` | `10.111.73.72` | 8 | 31.1 GB | 84G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-x-kubw-03` | `10.111.73.73` | 8 | 31.1 GB | 84G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-x-kubw-04` | `10.111.73.74` | 8 | 31.1 GB | 84G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |
| `prd-x-kubw-05` | `10.111.73.75` | 8 | 31.1 GB | 84G | Rocky 9.8 | `5.14.0-687.15.1.el9_8.x86_64` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 8 |
| Kubernetes nodes | 8 |
| Data-layer VMs | 0 |

---

## 4. Control-plane VIP

- **kube-vip:** `10.111.73.10` (interface: `ens192`)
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
