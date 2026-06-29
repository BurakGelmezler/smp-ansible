# Migros — VM Inventory

**Rendered:** 2026-06-29T08:56:25Z
**Inventory:** `customers/migros/`
**Env:** `prod`
**OS:** Rocky Linux 9.7 (all nodes)

> This file is **generated** by ansible role `customer-docs`. Do not edit by hand.
> Regenerate with: `ansible-playbook -i customers/migros/k8s.yml playbooks/docs.yml`.
> VM-level root/thor credentials live in the per-host vault-encrypted `host_vars/*.yml` files.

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
