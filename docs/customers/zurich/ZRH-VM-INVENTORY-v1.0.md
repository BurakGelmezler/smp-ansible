# ZRH VM Inventory v1.0

**Customer:** Zurich
**Environment:** PROD (Canlı Doğrulandı)
**Last Updated:** 2026-04-17
**Toplam:** 23 Linux + 1 Windows DC (müşteri tarafında, SMP kullanmıyor)

---

## 1. Network

| Zone | CIDR | Açıklama |
|------|------|----------|
| DMZ | `10.12.9.0/24` | Nginx API Gateway (dışa açık) |
| PROD | `192.168.74.0/24` | İç sunucular (K8s, data layer, NFS) |
| K8s Pod | `10.244.0.0/16` | Calico VXLAN |
| K8s Service | `10.96.0.0/12` | ClusterIP range |
| **K8s VIP** | `192.168.74.50` | kube-vip (control plane HA) |
| **GW VIP** | `10.12.9.50` | Keepalived (Nginx A/P) |

**DNS:** Upstream `8.8.8.8`, search domain `zurich.local`, cluster-internal CoreDNS.
**VPN:** SSL VPN gerekli.

---

## 2. SSH Credentials

### thor (Günlük kullanım — passwordless sudo)
```
User:        thor
SSH key:     ~/.ssh/zurich_thor
Sudo:        NOPASSWD ALL (via /etc/sudoers.d/thor)
```

Kullanım:
```bash
ssh -i ~/.ssh/zurich_thor thor@<ip>
ssh -i ~/.ssh/zurich_thor thor@<ip> "sudo <command>"
```

### root (Break-glass)
```
User:        root
Password:    ansible-vault encrypted in
             inventory/customers/zurich/group_vars/all/vault.yml
SSH key:     ~/.ssh/zurich_rsa (smp-zurich-admin)
```

Şifreyi görmek için:
```bash
ansible-vault view inventory/customers/zurich/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

---

## 3. Sunucu Listesi

### 3.1 DMZ — Nginx API Gateway
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-APGW-01 | 10.12.9.10 | 4 | 8 GB | 37G | 97G |
| ZRH-APGW-02 | 10.12.9.11 | 4 | 8 GB | 37G | 97G |

**VIP:** `10.12.9.50` (keepalived active/passive, ens33)

### 3.2 Kubernetes Cluster
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-KUBM-01 | 192.168.74.40 | Control Plane | 8 | 32 GB | 32G | 81G |
| ZRH-KUBM-02 | 192.168.74.16 | Control Plane | 8 | 32 GB | 37G | 97G |
| ZRH-KUBW-01 | 192.168.74.17 | Worker | 32 | 128 GB | 37G | 196G |
| ZRH-KUBW-02 | 192.168.74.18 | Worker | 32 | 128 GB | 37G | 196G |
| ZRH-KUBW-03 | 192.168.74.19 | Worker | 32 | 128 GB | 37G | 196G |

**Control Plane VIP:** `192.168.74.50` (kube-vip, ens33)

### 3.3 PostgreSQL Patroni
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-PSQL-01 | 192.168.74.20 | Patroni primary | 16 | 96 GB | 37G | 983G |
| ZRH-PSQL-02 | 192.168.74.21 | Replica | 16 | 96 GB | 37G | 983G |
| ZRH-PSQL-03 | 192.168.74.22 | Replica | 16 | 96 GB | 37G | 983G |

### 3.4 MongoDB ReplicaSet
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-MONG-01 | 192.168.74.23 | Primary | 16 | 64 GB | 37G | 196G |
| ZRH-MONG-02 | 192.168.74.24 | Secondary | 16 | 64 GB | 37G | 196G |
| ZRH-MONG-03 | 192.168.74.25 | Secondary | 16 | 64 GB | 37G | 196G |

### 3.5 Redis Sentinel
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-RDIS-01 | 192.168.74.26 | Master + Sentinel | 8 | 32 GB | 37G | 97G |
| ZRH-RDIS-02 | 192.168.74.27 | Slave + Sentinel | 8 | 32 GB | 37G | 97G |
| ZRH-RDIS-03 | 192.168.74.28 | Slave + Sentinel | 8 | 32 GB | 37G | 97G |

### 3.6 RabbitMQ Cluster
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-RBMQ-01 | 192.168.74.29 | disc | 8 | 32 GB | 37G | 196G |
| ZRH-RBMQ-02 | 192.168.74.30 | disc | 8 | 32 GB | 37G | 196G |
| ZRH-RBMQ-03 | 192.168.74.31 | disc | 8 | 32 GB | 37G | 196G |

### 3.7 Etcd Cluster (Patroni DCS)
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-ETCD-01 | 192.168.74.32 | 8 | 16 GB | 37G | 97G |
| ZRH-ETCD-02 | 192.168.74.33 | 8 | 16 GB | 37G | 97G |
| ZRH-ETCD-03 | 192.168.74.34 | 8 | 16 GB | 37G | 97G |

### 3.8 NFS Server
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-NFSS-01 | 192.168.74.35 | 8 | 32 GB | 37G | 196G |

**Export:** `/data/nfs/k8s-pvc` → `192.168.0.0/16`
**K8s StorageClass:** `nfs-client` (default, provisioner yüklü)

### 3.9 Rezerv (Kullanılmayan — müşteri VM'leri)
| Hostname | IP | Planlanan | Not |
|----------|-----|-----------|-----|
| ZRH-SRE-01 | 192.168.74.36 | Monitoring | K8s'te Helm ile kuruldu (smp-sre namespace) |
| ZRH-ELK-01 | 192.168.74.37 | Elasticsearch | K8s'te Helm ile kuruldu (observability ns) |
| ZRH-ELK-02 | 192.168.74.38 | Elasticsearch | K8s'te Helm ile kuruldu |
| ZRH-ELK-03 | 192.168.74.39 | Elasticsearch | K8s'te Helm ile kuruldu |
| ZRH-DC-01 | 192.168.74.10 | Windows Domain Controller | Müşteri AD, SMP bağlı değil |

---

## 4. OS / Kernel

- **OS:** Rocky Linux 9.7 (Blue Onyx)
- **Kernel:** 5.14.0-611.47.1.el9_7.x86_64
- **Containerd:** 2.2.3
- **Swap:** K8s node'larda kapalı
- **SELinux:** Permissive
- **Chrony:** Active (NTP)
- **Firewall:** Firewalld aktif, K8s pod/service CIDR trusted zone'da

---

## 5. Ansible Inventory

```
inventory/customers/zurich/
├── hosts.yml        # Data layer (etcd, PSQL, MONG, RDIS, RBMQ, NFS, NGX)
├── k8s.yml          # K8s cluster (KUBM, KUBW)
└── group_vars/
    ├── all/
    │   ├── main.yml    # Non-sensitive (DNS, timezone, TLS mode)
    │   └── vault.yml   # ansible-vault encrypted (passwords, tokens, unseal keys)
    └── nginx.yml       # APGW override (cert_provider=static, VIP)
```

### Deploy
```bash
# K8s cluster
ansible-playbook -i inventory/customers/zurich/k8s.yml playbooks/kubernetes.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Data layer (etcd + PSQL + MONG + RDIS + RBMQ)
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/data-layer.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# NFS
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/nfs.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Nginx API Gateway
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/gateway.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

---

## 6. Toplam Kaynak

| Metrik | Değer |
|--------|-------|
| Toplam vCPU | 245 |
| Toplam RAM | 912 GB |
| Toplam OS Disk | ~878 GB |
| Toplam /mnt/data | ~4.5 TB |
| Aktif Sunucu | 23 (Linux) |
| Rezerv | 5 VM (4 Linux + 1 Windows) |
