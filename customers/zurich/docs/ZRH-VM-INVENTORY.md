# ZURICH — VM Inventory

**Rendered:** 2026-04-20T15:24:36Z
**Inventory:** `customers/zurich/`
**Env:** `prod`
**OS:** Rocky Linux 9.7 (all nodes)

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


### 2.3 PostgreSQL (Patroni) (3 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-psql-01` | `192.168.74.20` |
| `zrh-y-psql-02` | `192.168.74.21` |
| `zrh-y-psql-03` | `192.168.74.22` |

### 2.4 MongoDB (3 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-mong-01` | `192.168.74.23` |
| `zrh-y-mong-02` | `192.168.74.24` |
| `zrh-y-mong-03` | `192.168.74.25` |

### 2.5 Redis Sentinel (3 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-rdis-01` | `192.168.74.26` |
| `zrh-y-rdis-02` | `192.168.74.27` |
| `zrh-y-rdis-03` | `192.168.74.28` |

### 2.6 RabbitMQ Cluster (3 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-rbmq-01` | `192.168.74.29` |
| `zrh-y-rbmq-02` | `192.168.74.30` |
| `zrh-y-rbmq-03` | `192.168.74.31` |

### 2.7 etcd (Patroni DCS) (3 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-etcd-01` | `192.168.74.32` |
| `zrh-y-etcd-02` | `192.168.74.33` |
| `zrh-y-etcd-03` | `192.168.74.34` |

### 2.8 SeaweedFS (S3) (1 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-swfs-01` | `192.168.74.37` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 16 |
| Kubernetes nodes | 0 |
| Data-layer VMs | 15 |

---

## 4. Control-plane VIP

- **kube-vip:** `?` (interface: `ens33`)
- **Cluster name:** `zurich`
