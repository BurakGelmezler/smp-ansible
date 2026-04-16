# Zurich — SMP Deployment Guide

**Customer:** Zurich
**Environment:** PROD (Canlı Doğrulandı)
**Last Updated:** 2026-04-16
**Deployed By:** SmartMessage DevOps

> 🔐 **Secrets:** Tüm credentials (SSH password, Vault tokens, unseal keys) `inventory/customers/zurich/group_vars/all/vault.yml` içinde **ansible-vault** ile şifreli. Vault password 1Password'de (`sm.ansible/zurich-vault-password` entry).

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
- **Upstream:** `8.8.8.8`
- **Search domain:** `zurich.local`
- **Cluster-internal:** CoreDNS (K8s)

### SSH
- **User:** `root`
- **Password / Key:** ansible-vault (`vault.yml`) veya `~/.ssh/zurich_rsa`

---

## 2. Sunucu Envanteri

**Toplam:** 24 sunucu. (ZRH-SRE01, ZRH-ELK01/02/03 VM'leri kaldırılacak — observability K8s'e Helm ile kurulur. ZRH-DC01 müşteriye ait, SMP bağlı değil.)
**OS:** Rocky Linux 9.7 (Blue Onyx) — Kernel 5.14.0-611.47.1
**Hostname Convention:** `ZRH-{ROLE}{NN}`

### Aktif Kullanılan Sunucular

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

#### NFS Server
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-NFSS01 | 192.168.74.35 | 8 | 32 GB | 37G | 196G |

### Rezerv / Kullanılmayan Sunucular
Bu sunucular Zurich tarafından provision edildi ama biz kullanmıyoruz:

| Hostname | IP | Planlanan Rol | Durum |
|----------|-----|--------------|-------|
| ZRH-SRE01 | 192.168.74.36 | Monitoring/SRE | ❌ K8s'e Helm ile deploy edilecek |
| ZRH-ELK01 | 192.168.74.37 | Elasticsearch | ❌ K8s'e Helm ile deploy edilecek |
| ZRH-ELK02 | 192.168.74.38 | Elasticsearch | ❌ K8s'e Helm ile deploy edilecek |
| ZRH-ELK03 | 192.168.74.39 | Elasticsearch | ❌ K8s'e Helm ile deploy edilecek |
| ZRH-DC01 | 192.168.74.10 | Windows Domain Controller | ❌ SMP bağlı değil (müşteri AD/DNS için) |

---

## 3. Kubernetes

| Alan | Değer |
|------|-------|
| **Version** | v1.35.4 |
| **Runtime** | containerd 2.2.3 |
| **CNI** | Calico v3.29.3 (VXLANCrossSubnet) |
| **Pod CIDR** | 10.244.0.0/16 |
| **Service CIDR** | 10.96.0.0/12 |
| **NodePort Range** | 30000-32767 |

### HA — kube-vip (L2 ARP + Leader Election)
| Alan | Değer |
|------|-------|
| **VIP** | 192.168.74.50 |
| **Interface** | ens33 |
| **Image** | ghcr.io/kube-vip/kube-vip:v0.8.9 |

### Storage
| StorageClass | Provisioner | Backend |
|-------------|-------------|---------|
| `nfs-client` *(default)* | nfs-subdir-external-provisioner | NFS 192.168.74.35:/data/nfs/k8s-pvc |

### Tools
- **Helm:** v3.20.2 (ZRH-KM01'de kurulu)
- **kubectl:** tüm master'larda `/root/.kube/config` hazır

---

## 4. Vault (HashiCorp)

| Alan | Değer |
|------|-------|
| **Chart** | hashicorp/vault |
| **Namespace** | `vault` |
| **Mode** | HA — Raft Backend |
| **Replicas** | 3 (vault-0, vault-1, vault-2) |
| **Storage** | 10Gi per replica (NFS PV) |

### Erişim
- **In-cluster:** `http://vault.vault.svc.cluster.local:8200`
- **UI (NodePort):** `http://<any-worker-ip>:30820`
- **Worker IPs:** 192.168.74.17 / .18 / .19

### PKI (Vault PKI Engine)
| Alan | Değer |
|------|-------|
| **Root CA** | SmartMessage Internal Root CA |
| **Intermediate CA** | SmartMessage Production Intermediate CA |
| **Mount** | `pki_int` |
| **PKI Roles** | data-cluster-svr-cli, data-server-only, data-client-only, ingress-tls |
| **AppRole** | `ansible-pki` (data layer cert issuance) |

**Secrets (unseal keys, root token, AppRole id/secret):** `inventory/customers/zurich/group_vars/all/vault.yml` (ansible-vault encrypted).

### Unseal (pod restart sonrası)
```bash
ansible-vault view inventory/customers/zurich/group_vars/all/vault.yml
# unseal_keys'ten 3 key al, vault-{0,1,2}'ye uygula
```

---

## 5. NFS Server

| Alan | Değer |
|------|-------|
| **Host** | ZRH-NFSS01 (192.168.74.35) |
| **Export Path** | `/data/nfs/k8s-pvc` |
| **Export Mask** | `192.168.0.0/16` |

---

## 6. Ansible Deployment

### Repo & Branch
```
https://gitlab.com/smartmessage/devops-team/sm.ansible
Branch: main (veya feature branch → MR to main)
```

### Inventory Yapısı
```
inventory/customers/zurich/
├── hosts.yml                    # Data layer (etcd, PSQL, MONG, RDIS, RBMQ, NFS, NGX)
├── k8s.yml                      # Kubernetes cluster
└── group_vars/all/
    ├── main.yml                 # Non-sensitive config (DNS, timezone, TLS mode)
    └── vault.yml                # ansible-vault encrypted (passwords, tokens)
```

### Vault Password
```bash
# 1Password'den al
export ANSIBLE_VAULT_PASSWORD_FILE=~/.config/ansible/zurich-vault-pass
echo "$VAULT_PASS" > $ANSIBLE_VAULT_PASSWORD_FILE
chmod 600 $ANSIBLE_VAULT_PASSWORD_FILE
```

### Deploy Komutları
```bash
# K8s cluster (2 master + 3 worker + kube-vip + Calico + NFS provisioner)
ansible-playbook -i inventory/customers/zurich/k8s.yml playbooks/kubernetes.yml \
  --private-key=~/.ssh/zurich_rsa

# NFS server
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/nfs.yml \
  --private-key=~/.ssh/zurich_rsa

# Data layer (PSQL Patroni, MONG ReplicaSet, RDIS Sentinel, RBMQ cluster)
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/data-layer.yml \
  --private-key=~/.ssh/zurich_rsa

# Nginx DMZ (NGX01-02)
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/gateway.yml \
  --private-key=~/.ssh/zurich_rsa
```

### Helm Deploy — Vault
```bash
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

## 7. Kurulum Durumu

| # | Faz | Durum | Not |
|---|-----|-------|-----|
| 1 | Sunucu hazırlık (hostname, dnf update, SSH key, /etc/hosts) | ✅ | |
| 2 | K8s cluster (kube-vip HA + Calico) | ✅ | v1.35.4 |
| 3 | Helm kurulumu | ✅ | v3.20.2 |
| 4 | NFS Server (ZRH-NFSS01) | ✅ | |
| 5 | NFS provisioner (K8s StorageClass) | ✅ | nfs-client |
| 6 | Vault HA deploy | ✅ | 3 replica, unsealed |
| 7 | Vault PKI engine (Root CA + Intermediate + AppRole) | ✅ | Production Intermediate |
| 8 | PostgreSQL 18 Patroni cluster | ✅ | Leader + 2 Replica streaming |
| 9 | MongoDB ReplicaSet | ✅ | |
| 10 | Redis Sentinel | ✅ | 8.6.1 |
| 11 | RabbitMQ Cluster | ✅ | 4.2.x |
| 12 | Nginx DMZ (NGX01-02) | ⏳ | |
| 13 | SMP Helm deploy | ⏳ | |
| 14 | Observability (ELK, Prometheus, Grafana — Helm, K8s içi) | ⏳ | |

---

## 8. Versiyonlar

| Servis | Version | Not |
|--------|---------|-----|
| PostgreSQL | 18.3 | repo auto-updates to latest 18.x |
| MongoDB | 8.0 | |
| RabbitMQ | 4.2.x | Erlang 27.3.x |
| Redis | 8.6.1 | split version in Ansible: 8.6 + patch 1 |
| Dragonfly | 1.37.0 | |
| Kubernetes | 1.35.4 | |

---

## 9. Post-Install Tasks

### Password Rotation (Kurulum Sonrası)
- [ ] Root SSH password rotation (24 sunucu) → vault.yml güncelle
- [ ] Vault initial root token **revoke** + namespace-based token'lar oluştur
- [ ] PostgreSQL patroni replication password
- [ ] MongoDB keyfile + admin password
- [ ] Redis auth password
- [ ] RabbitMQ admin password

### Backup
- [ ] Vault unseal keys → 1Password/Bitwarden (`sm.ansible/zurich-unseal-keys`)
- [ ] Etcd snapshot schedule (daily cron)
- [ ] PostgreSQL `pg_basebackup` schedule
- [ ] MongoDB `mongodump` schedule
- [ ] NFS rsync backup

### Monitoring
- [ ] ELK + Prometheus + Grafana Helm deploy (K8s içi)
- [ ] Alerting rules (disk, memory, patroni leader, rabbitmq cluster health)

---

## 10. Referans

- Ansible role'leri ve playbook'lar: `roles/`, `playbooks/`
- Vault PKI setup script: `scripts/vault-pki-setup.sh`
- cert_service_map (servis → PKI role): `roles/vault-certificates/defaults/main.yml`
