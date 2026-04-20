# ZURICH — VM Inventory

**Rendered:** 2026-04-20T13:19:01Z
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


### 2.1 Kubernetes Control Plane (3 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-kubm-01` | `192.168.74.40` |
| `zrh-y-kubm-02` | `192.168.74.16` |
| `zrh-y-kubm-03` | `192.168.74.41` |

### 2.2 Kubernetes Workers (3 nodes)

| Hostname | IP |
|----------|-----|
| `zrh-y-kubw-01` | `192.168.74.17` |
| `zrh-y-kubw-02` | `192.168.74.18` |
| `zrh-y-kubw-03` | `192.168.74.19` |

---

## 3. Totals

| Metric | Count |
|--------|-------|
| Total VMs (unique) | 6 |
| Kubernetes nodes | 6 |
| Data-layer VMs | 0 |

---

## 4. Control-plane VIP

- **kube-vip:** `192.168.74.50` (interface: `ens33`)
- **Cluster name:** `zurich`
