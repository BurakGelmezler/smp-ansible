# Zurich — SMP Deployment Access Guide

**Customer:** Zurich
**Environment:** PROD
**Last Updated:** 2026-04-16
**Deployed By:** SmartMessage DevOps

> ⚠️ **CONFIDENTIAL** — Bu dosya hassas credential içerir. Yetkisiz kişilerle paylaşmayın.
> Kurulum sonrası tüm default password'ler değiştirilecektir.

---

## 1. Network & Access

### VPN
Zurich sunucularına erişim için **SSL VPN** bağlantısı gereklidir.

### Subnet'ler
| Zone | CIDR | Açıklama |
|------|------|----------|
| DMZ | `10.12.9.0/24` | Nginx reverse proxy (dışa açık) |
| PROD | `192.168.74.0/24` | Tüm iç sunucular |
| K8s Pod | `10.244.0.0/16` | K8s pod network (Calico) |
| K8s Service | `10.96.0.0/12` | K8s ClusterIP service range |

### DNS
- **Primary:** `192.168.74.10` (Domain Controller)
- **Fallback:** `1.1.1.1`
- **Search domain:** `zurich.local`

---

## 2. Sunucu Envanteri

**Toplam:** 29 sunucu (28 Linux + 1 Windows)
**OS:** Rocky Linux 9.7 (Blue Onyx)
**Kernel:** 5.14.0-611.47.1
**Hostname Convention:** `ZRH-{ROLE}{NN}`

### SSH Erişim
| Credential | Değer |
|-----------|-------|
| User | `root` |
| Password | `Odc123456!` *(kurulum sonrası değiştirilecek)* |
| SSH Key | `~/.ssh/zurich_rsa` (smp-zurich-admin) |

### Sunucu Listesi

#### DMZ — Nginx Reverse Proxy
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-NGX01 | 10.12.9.10 | 4 | 8 GB | 37G | 97G |
| ZRH-NGX02 | 10.12.9.11 | 4 | 8 GB | 37G | 97G |

#### Kubernetes Cluster
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-KM01 | 192.168.74.40 | Control Plane | 8 | 32 GB | 32G | 81G |
| ZRH-KM02 | 192.168.74.16 | Control Plane | 8 | 32 GB | 37G | 97G |
| ZRH-KW01 | 192.168.74.17 | Worker | 32 | 128 GB | 37G | 196G |
| ZRH-KW02 | 192.168.74.18 | Worker | 32 | 128 GB | 37G | 196G |
| ZRH-KW03 | 192.168.74.19 | Worker | 32 | 128 GB | 37G | 196G |

#### Data Layer — PostgreSQL Patroni
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-PSQL01 | 192.168.74.20 | 16 | 96 GB | 37G | 983G |
| ZRH-PSQL02 | 192.168.74.21 | 16 | 96 GB | 37G | 983G |
| ZRH-PSQL03 | 192.168.74.22 | 16 | 96 GB | 37G | 983G |

#### Data Layer — MongoDB ReplicaSet
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-MONG01 | 192.168.74.23 | 16 | 64 GB | 37G | 196G |
| ZRH-MONG02 | 192.168.74.24 | 16 | 64 GB | 37G | 196G |
| ZRH-MONG03 | 192.168.74.25 | 16 | 64 GB | 37G | 196G |

#### Data Layer — Redis Sentinel
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-RDIS01 | 192.168.74.26 | 8 | 32 GB | 37G | 97G |
| ZRH-RDIS02 | 192.168.74.27 | 8 | 32 GB | 37G | 97G |
| ZRH-RDIS03 | 192.168.74.28 | 8 | 32 GB | 37G | 97G |

#### Data Layer — RabbitMQ Cluster
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-RBMQ01 | 192.168.74.29 | 8 | 32 GB | 37G | 196G |
| ZRH-RBMQ02 | 192.168.74.30 | 8 | 32 GB | 37G | 196G |
| ZRH-RBMQ03 | 192.168.74.31 | 8 | 32 GB | 37G | 196G |

#### Etcd Cluster (Patroni DCS)
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-ETC01 | 192.168.74.32 | 8 | 16 GB | 37G | 97G |
| ZRH-ETC02 | 192.168.74.33 | 8 | 16 GB | 37G | 97G |
| ZRH-ETC03 | 192.168.74.34 | 8 | 16 GB | 37G | 97G |

#### Infrastructure
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-NFSS01 | 192.168.74.35 | NFS Server | 8 | 32 GB | 37G | 196G |
| ZRH-SRE01 | 192.168.74.36 | Monitoring/SRE | 8 | 32 GB | 37G | 196G |
| ZRH-ELK01 | 192.168.74.37 | Elasticsearch | 8 | 16 GB | 37G | 196G |
| ZRH-ELK02 | 192.168.74.38 | Elasticsearch | 8 | 16 GB | 37G | 196G |
| ZRH-ELK03 | 192.168.74.39 | Elasticsearch | 8 | 16 GB | 37G | 196G |
| ZRH-DC01 | 192.168.74.10 | Windows DC | 1 | 8 GB | 100G | - |

---

## 3. Kubernetes

### Cluster Info
| Alan | Değer |
|------|-------|
| **Version** | v1.35.4 |
| **Runtime** | containerd 2.2.3 |
| **CNI** | Calico v3.29.3 (VXLANCrossSubnet) |
| **Pod CIDR** | 10.244.0.0/16 |
| **Service CIDR** | 10.96.0.0/12 |
| **NodePort Range** | 30000-32767 |
| **DNS Domain** | cluster.local |

### HA — kube-vip
| Alan | Değer |
|------|-------|
| **VIP** | 192.168.74.50 |
| **Mode** | L2 ARP + Leader Election |
| **Interface** | ens33 |
| **kube-vip Version** | v0.8.9 |

### Control Plane Erişim
```bash
# Herhangi bir master'dan
ssh -i ~/.ssh/zurich_rsa root@192.168.74.40  # ZRH-KM01
kubectl get nodes

# Dışarıdan kubectl ile (VPN üzerinden)
# kubeconfig: /etc/kubernetes/admin.conf (master'lardan kopyala)
```

### Storage
| StorageClass | Provisioner | Backend | Reclaim |
|-------------|-------------|---------|---------|
| `nfs-client` *(default)* | nfs-subdir-external-provisioner | NFS (192.168.74.35:/data/nfs/k8s-pvc) | Retain |

### Tools
- **Helm:** v3.20.2 (ZRH-KM01'de kurulu)

---

## 4. Vault (HashiCorp)

### Deployment
| Alan | Değer |
|------|-------|
| **Chart** | hashicorp/vault |
| **Namespace** | `vault` |
| **Mode** | HA — Raft Backend |
| **Replicas** | 3 (vault-0, vault-1, vault-2) |
| **Storage** | 10Gi per replica (NFS PV) |

### Erişim
| Alan | Değer |
|------|-------|
| **In-cluster URL** | `http://vault.vault.svc.cluster.local:8200` |
| **Active Service** | `http://vault-active.vault.svc.cluster.local:8200` |
| **UI (NodePort)** | `http://<any-node-ip>:30820` |
| **Dışarıdan** | `http://192.168.74.40:30820` (örnek) |

### 🔐 Unseal Keys (CRITICAL — Güvenli Sakla!)
**Threshold:** 3 of 5

```
Key 1: mxZlTFNpmVGY1ahToqNuvdcNJZL6M7wHUvPjvHKI/k4H
Key 2: xtPpg8+m+NrcP5Bt1Pl9cZaEU30bJjO0wK9qjGpL9bzs
Key 3: +Pv64XQe1aeR06ISHNR+DoXMEfZtnF86O7HghhoLOOwe
Key 4: gGW3umrjL/8QzDoZFd/p2CjXX7HWZkIh2JD/VQ8WZNA1
Key 5: NTz8EfjbEehPUqz68L6H0RGrTvn8x5yf3cp6pFTzYl0h
```

### 🔐 Root Token
```
hvs.pu3q1ecXt8uLhxWbLCBDceQK
```

### Unseal Komutları (pod restart sonrası)
```bash
# Her vault pod için (vault-0, vault-1, vault-2):
kubectl exec -n vault vault-0 -- vault operator unseal <KEY1>
kubectl exec -n vault vault-0 -- vault operator unseal <KEY2>
kubectl exec -n vault vault-0 -- vault operator unseal <KEY3>
```

### Raft Peers
```bash
kubectl exec -n vault vault-0 -- vault login <ROOT_TOKEN>
kubectl exec -n vault vault-0 -- vault operator raft list-peers
```

---

## 5. NFS Server

### Server Info
| Alan | Değer |
|------|-------|
| **Host** | ZRH-NFSS01 (192.168.74.35) |
| **Export Path** | `/data/nfs/k8s-pvc` |
| **Export Config** | `/etc/exports` → `192.168.0.0/16` |

### Client Mount
```bash
mount -t nfs 192.168.74.35:/data/nfs/k8s-pvc /mnt/nfs
```

---

## 6. Data Layer *(Henüz Kurulmadı)*

Kurulum planı:
1. PostgreSQL Patroni cluster (PSQL01-03) — Etcd DCS
2. MongoDB ReplicaSet (MONG01-03)
3. Redis Sentinel (RDIS01-03)
4. RabbitMQ Cluster (RBMQ01-03)

### TLS Certificate
- **Provider:** Vault PKI *(planlanan)*
- **Fallback:** Self-signed static certs

---

## 7. Ansible Deployment

### Repo
```
https://gitlab.com/smartmessage/devops-team/sm.ansible
Branch: zurich
```

### Inventory Files
- `inventory/prod/hosts.yml` — Data layer (PSQL, MONG, RDIS, RBMQ, NFS, SRE, ELK, NGX)
- `inventory/prod-k8s/hosts.yml` — Kubernetes cluster

### Deploy Komutları
```bash
# K8s cluster (2 master + 3 worker + kube-vip + Calico + NFS provisioner)
ansible-playbook -i inventory/prod-k8s/hosts.yml playbooks/kubernetes.yml \
  --private-key=~/.ssh/zurich_rsa

# NFS server
ansible-playbook -i inventory/prod/hosts.yml playbooks/nfs.yml \
  --private-key=~/.ssh/zurich_rsa

# Data layer (PSQL, MONG, RDIS, RBMQ)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --private-key=~/.ssh/zurich_rsa

# Nginx DMZ
ansible-playbook -i inventory/prod-gw/hosts.yml playbooks/gateway.yml \
  --private-key=~/.ssh/zurich_rsa
```

### Helm Deploy Komutları
```bash
# Vault (HA Raft)
helm install vault hashicorp/vault \
  --namespace vault --create-namespace \
  --set server.ha.enabled=true \
  --set server.ha.replicas=3 \
  --set server.ha.raft.enabled=true \
  --set server.dataStorage.enabled=true \
  --set server.dataStorage.size=10Gi \
  --set ui.enabled=true \
  --set ui.serviceType=NodePort \
  --set ui.serviceNodePort=30820
```

---

## 8. Kurulum Sırası

Tamamlanan adımlar ✅, bekleyen ⏳

| # | Faz | Durum | Not |
|---|-----|-------|-----|
| 1 | Sunucu hazırlık (hostname, dnf update, SSH key, /etc/hosts) | ✅ | |
| 2 | K8s cluster (kube-vip HA + Calico) | ✅ | v1.35.4 |
| 3 | Helm kurulumu | ✅ | v3.20.2 |
| 4 | NFS Server (ZRH-NFSS01) | ✅ | |
| 5 | NFS provisioner (K8s StorageClass) | ✅ | nfs-client |
| 6 | Vault HA deploy | ✅ | Unsealed, 3 replica |
| 7 | PostgreSQL Patroni cluster | ⏳ | |
| 8 | MongoDB ReplicaSet | ⏳ | |
| 9 | Redis Sentinel | ⏳ | |
| 10 | RabbitMQ Cluster | ⏳ | |
| 11 | Nginx DMZ (NGX01-02) | ⏳ | |
| 12 | SMP Helm deploy | ⏳ | |
| 13 | Observability (ELK, Prometheus, Grafana) | ⏳ | |

---

## 9. Post-Install Tasks

### Password Rotation (Kurulum Sonrası)
- [ ] Root SSH password rotation (27 sunucu)
- [ ] Vault initial root token revoke + namespace-based auth
- [ ] PostgreSQL patroni replication password
- [ ] MongoDB keyfile + admin password
- [ ] Redis auth password
- [ ] RabbitMQ admin password
- [ ] Domain Controller account password

### Backup
- [ ] Vault unseal keys → secure vault (1Password/Bitwarden)
- [ ] Etcd snapshot schedule (daily)
- [ ] PostgreSQL pg_basebackup schedule
- [ ] MongoDB mongodump schedule
- [ ] NFS rsync backup
