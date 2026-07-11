# Türkiye Sigorta (MIP) — VM Inventory

**Rendered:** 2026-07-11 (hand-authored — live `kubectl` + configmap'ten)
**Inventory:** `customers/turkiyesigorta/`
**Env:** `prod`
**OS:** RHEL 9.8 (Plow), kernel `5.14.0-687.15.1.el9_8.x86_64` (tüm k8s node'ları)

> Bu cluster müşteri-ownlı (kubeadm). Donanım değerleri `kubectl get nodes`
> capacity'den; data VM donanımı henüz ölçülmedi (`?`). Data VM'lere PAM
> `launch <id>` ile girip `nproc`/`free -g`/`df -h` ile doldurulacak.

---

## 1. Hostname standardı

```
{L1|W1}-MIP{ROLE}NN[-PROD]
 |    |    |     |
 |    |    |     └─ instance index (01, 02, …)
 |    |    └─ role: K8SMST, K8SWRK, MNGDB, RDS, RBTMQ, APIGW, PRXY, SRE, UTIL
 |    └─ platform/DC kodu: MIP
 └─ L1 = Linux, W1 = Windows
```

---

## 2. Nodes by role

### 2.1 Kubernetes Control Plane (3 node)

| Hostname | k8s | IP | vCPU | RAM | OS | Kernel |
|----------|-----|----|------|-----|----|--------|
| `L1-MIPK8SMST01` | node1 | `172.18.248.116` | 16 | 62.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |
| `L1-MIPK8SMST02` | node2 | `172.18.248.117` | 16 | 62.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |
| `L1-MIPK8SMST03` | node3 | `172.18.248.118` | 16 | 62.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |

### 2.2 Kubernetes Workers (5 node)

| Hostname | k8s | IP | vCPU | RAM | OS | Kernel |
|----------|-----|----|------|-----|----|--------|
| `L1-MIPK8SWRK01` | node4 | `172.18.248.119` | 32 | 125.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |
| `L1-MIPK8SWRK02` | node5 | `172.18.248.120` | 32 | 125.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |
| `L1-MIPK8SWRK03` | node6 | `172.18.248.121` | 32 | 125.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |
| `L1-MIPK8SWRK04` | node7 | `172.18.248.122` | 32 | 125.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |
| `L1-MIPK8SWRK05` | node8 | `172.18.248.123` | 32 | 125.3 GB | RHEL 9.8 | `5.14.0-687.15.1.el9_8` |

### 2.3 MongoDB ReplicaSet (3 node)

| Hostname | IP | vCPU | RAM | Disk | Not |
|----------|----|------|-----|------|-----|
| `L1-MIPMNGDB01` | `172.18.248.130` | ? | ? | ? | :27017 |
| `L1-MIPMNGDB02` | `172.18.248.131` | ? | ? | ? | :27017 |
| `L1-MIPMNGDB03` | `172.18.248.132` | ? | ? | ? | :27017 |

### 2.4 Redis Sentinel (3 node)

| Hostname | IP | vCPU | RAM | Disk | Not |
|----------|----|------|-----|------|-----|
| `L1-MIPRDS01` | `172.18.248.127` | ? | ? | ? | :26379 |
| `L1-MIPRDS02` | `172.18.248.128` | ? | ? | ? | :26379 |
| `L1-MIPRDS03` | `172.18.248.129` | ? | ? | ? | :26379 |

### 2.5 RabbitMQ Cluster (3 node + VIP)

| Hostname | IP | Not |
|----------|----|----|
| VIP | `172.18.248.239` | :5672 (app'lerin bağlandığı) |
| `L1-MIPRBTMQ01/02/03` | ? | keepalived arkası |

### 2.6 Edge / yönetim

| Hostname | IP | Rol |
|----------|----|----|
| `L1-MIPAPIGW01/02` | ? | API gateway |
| `L1-MIPPRXY01/02` | ? | reverse proxy |
| `L1-MIPSRE01` | `172.18.248.135` | SRE jump (secret 860) |
| `W1-MIPUTIL01` | `172.18.248.138` | Windows util (secret 839) |
| `W1-PAMDE01` | `172.18.240.10` | Delinea PAM |

### 2.7 Dış / müşteri-yönetimli

| Hostname | IP | Port | Not |
|----------|----|----|-----|
| `TS3402-GLBLST3.trs.local` | `172.18.247.43` | 1433 | **MSSQL / SQL Server** (muhtemelen AlwaysOn AG listener) — SmartMessage yönetmiyor. DB'ler: smpcommon, smpidentity, smpcampaignmanager, smpcontentbuilder, smpjourneymanager, smpotpmanager, smpstorage |

---

## 3. Cluster özet

| Key | Value |
|-----|-------|
| K8s | kubeadm `v1.30.4` |
| API server | `https://172.18.248.116:6443` |
| Pod CIDR | `10.183.64.0/18` |
| Service CIDR | `10.183.0.0/18` |
| Server subnet | `172.18.248.0/24` |
| Ingress VIP (iç/dış) | `172.17.40.69` / `172.17.40.61` |
| Namespaces | `smp` (2.12.x), `smartmessage` (2.11.x), `ingress-man`, `instana-agent`, `kubernetes-dashboard` |
