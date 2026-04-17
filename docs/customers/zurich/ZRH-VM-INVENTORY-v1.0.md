# ZRH VM Inventory v1.0

**Customer:** Zurich
**Environment:** PROD (Canlı Doğrulandı)
**Last Updated:** 2026-04-17
**DC:** Bulutistan (Y)
**Toplam:** 22 Linux (aktif SMP) + 1 Linux SeaweedFS

**Hostname Standardı:** `ZRH-Y-<ROL>-NN`
- `ZRH` = Zurich müşterisi
- `Y` = **Bulutistan** DC (X = Doruk Net, Y = Bulutistan)
- `<ROL>` = 4 karakterli rol kodu (APGW, KUBM, KUBW, PSQL, MONG, RDIS, RBMQ, ETCD, NFSS, SWFS)
- `NN` = sıra (01, 02, 03...)

Not: DC kaldırıldığı için Linux VM'leri `zurich.local` domain'inden `realm leave` ile çıkarılacak. (Bkz: Section 12 — Domain Leave)

---

## 1. Network

| Zone | CIDR | Açıklama |
|------|------|----------|
| DMZ | `10.12.9.0/24` | Nginx API Gateway (dışa açık) |
| PROD | `192.168.74.0/24` | İç sunucular (K8s, data layer, NFS, SeaweedFS) |
| K8s Pod | `10.244.0.0/16` | Calico VXLAN |
| K8s Service | `10.96.0.0/12` | ClusterIP range |
| **K8s VIP** | `192.168.74.50` | kube-vip (control plane HA) |
| **GW VIP** | `10.12.9.50` | Keepalived (Nginx A/P) |

**DNS:** Upstream `8.8.8.8` / `8.8.4.4` (domain-leave sonrası).
**Search domain:** Kaldırıldı (eski `zurich.local` temizlendi).
**VPN:** SSL VPN gerekli.

---

## 2. SSH Credentials

### thor (Günlük kullanım — passwordless sudo)
```
User:        thor
SSH key:     ~/.ssh/zurich_thor
Sudo:        NOPASSWFS ALL (via /etc/sudoers.d/thor)
```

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

### Domain admin (realm leave için)
```
User:        devops@zurich.local
Password:    Master.23
Kullanım:    realm leave --user=devops zurich.local
             (vault.yml → vault_ad_leave_password)
```

---

## 3. Sunucu Listesi

### 3.1 DMZ — Nginx API Gateway
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-Y-APGW-01 | 10.12.9.10 | 4 | 8 GB | 37G | 97G |
| ZRH-Y-APGW-02 | 10.12.9.11 | 4 | 8 GB | 37G | 97G |

**VIP:** `10.12.9.50` (keepalived active/passive, ens33)

### 3.2 Kubernetes Cluster
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-Y-KUBM-01 | 192.168.74.40 | Control Plane | 8 | 32 GB | 32G | 81G |
| ZRH-Y-KUBM-02 | 192.168.74.16 | Control Plane | 8 | 32 GB | 37G | 97G |
| ZRH-Y-KUBW-01 | 192.168.74.17 | Worker | 32 | 128 GB | 37G | 196G |
| ZRH-Y-KUBW-02 | 192.168.74.18 | Worker | 32 | 128 GB | 37G | 196G |
| ZRH-Y-KUBW-03 | 192.168.74.19 | Worker | 32 | 128 GB | 37G | 196G |

**Control Plane VIP:** `192.168.74.50` (kube-vip, ens33)

### 3.3 PostgreSQL Patroni
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-Y-PSQL-01 | 192.168.74.20 | Patroni primary | 16 | 96 GB | 37G | 983G |
| ZRH-Y-PSQL-02 | 192.168.74.21 | Replica | 16 | 96 GB | 37G | 983G |
| ZRH-Y-PSQL-03 | 192.168.74.22 | Replica | 16 | 96 GB | 37G | 983G |

### 3.4 MongoDB ReplicaSet
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-Y-MONG-01 | 192.168.74.23 | Primary | 16 | 64 GB | 37G | 196G |
| ZRH-Y-MONG-02 | 192.168.74.24 | Secondary | 16 | 64 GB | 37G | 196G |
| ZRH-Y-MONG-03 | 192.168.74.25 | Secondary | 16 | 64 GB | 37G | 196G |

### 3.5 Redis Sentinel
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-Y-RDIS-01 | 192.168.74.26 | Master + Sentinel | 8 | 32 GB | 37G | 97G |
| ZRH-Y-RDIS-02 | 192.168.74.27 | Slave + Sentinel | 8 | 32 GB | 37G | 97G |
| ZRH-Y-RDIS-03 | 192.168.74.28 | Slave + Sentinel | 8 | 32 GB | 37G | 97G |

### 3.6 RabbitMQ Cluster
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-Y-RBMQ-01 | 192.168.74.29 | disc | 8 | 32 GB | 37G | 196G |
| ZRH-Y-RBMQ-02 | 192.168.74.30 | disc | 8 | 32 GB | 37G | 196G |
| ZRH-Y-RBMQ-03 | 192.168.74.31 | disc | 8 | 32 GB | 37G | 196G |

### 3.7 Etcd Cluster (Patroni DCS)
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-Y-ETCD-01 | 192.168.74.32 | 8 | 16 GB | 37G | 97G |
| ZRH-Y-ETCD-02 | 192.168.74.33 | 8 | 16 GB | 37G | 97G |
| ZRH-Y-ETCD-03 | 192.168.74.34 | 8 | 16 GB | 37G | 97G |

### 3.8 NFS Server
| Hostname | IP | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|-----|---------|-----------|
| ZRH-Y-NFSS-01 | 192.168.74.35 | 8 | 32 GB | 37G | 196G |

**Export:** `/data/nfs/k8s-pvc` → `192.168.0.0/16`
**K8s StorageClass:** `nfs-client` (default, provisioner yüklü)

### 3.9 SeaweedFS (S3-compatible Object Storage)
| Hostname | IP | Role | vCPU | RAM | OS Disk | /mnt/data |
|----------|-----|------|------|-----|---------|-----------|
| ZRH-Y-SWFS-01 | 192.168.74.37 | master + volume + filer + s3 (single-node) | 8 | 16 GB | 37G | 196G |

**Önceki durum:** Bu VM eski `ZRH-ELK-01 (artık ZRH-Y-SWFS-01)` idi. Elasticsearch için kullanılacaktı; ECK operator K8s'e geçince rolü değişti.
**Yeni rol:** SeaweedFS all-in-one node — Ansible role `seaweedfs`, distributed=false, replication=000.
**Portlar:**
- Master: 9333 (cluster coordination)
- Volume: 8080 (raw chunks)
- Filer: 8888 (POSIX-like FS API)
- **S3: 8333** (S3 API — SMP media uploads vs. için)

**Deploy:**
```bash
ansible-playbook -i inventory/customers/zurich/hosts.yml \
  playbooks/seaweedfs.yml --limit seaweedfs \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

### 3.10 Kullanımdan Kaldırılanlar
| Önceki Hostname | IP | Durum | Neden |
|-----------------|-----|-------|-------|
| ~~ZRH-ELK-01 (artık ZRH-Y-SWFS-01)~~ | 192.168.74.37 | → **ZRH-Y-SWFS-01** | SeaweedFS olarak yeniden tanımlandı |
| ~~ZRH-ELK-02~~ | 192.168.74.38 | Kaldırılacak | ECK operator K8s'te (smp-observability) |
| ~~ZRH-ELK-03~~ | 192.168.74.39 | Kaldırılacak | ECK operator K8s'te |
| ~~ZRH-SRE-01~~ | 192.168.74.36 | Kaldırılacak | smp-sre namespace'i K8s'te |
| ~~ZRH-DC-01~~ | 192.168.74.10 | Kaldırıldı | Müşteri AD yok — Linux'lar domain-leave |

---

## 4. OS / Kernel

- **OS:** Rocky Linux 9.7 (Blue Onyx)
- **Kernel:** 5.14.0-611.47.1.el9_7.x86_64
- **Containerd:** 2.2.3
- **Swap:** K8s node'larda kapalı
- **SELinux:** Permissive
- **Chrony:** Active (NTP)
- **Firewall:** Firewalld aktif, K8s pod/service CIDR trusted zone'da
- **Domain:** Linux'lar `zurich.local`'den çıkarıldı (Section 12)

---

## 5. Ansible Inventory

```
inventory/customers/zurich/
├── hosts.yml        # Data layer + SWFS + NGX  (zrh-y-etcd/psql/mong/rdis/rbmq/nfss/swfs/apgw)
├── k8s.yml          # K8s cluster              (zrh-y-kubm/kubw)
└── group_vars/
    ├── all/
    │   ├── main.yml    # Non-sensitive (DNS, timezone, TLS mode, rancher.enabled)
    │   └── vault.yml   # ansible-vault encrypted (passwords, tokens, unseal keys)
    └── nginx.yml       # APGW override (cert_provider=static, VIP)
```

### Deploy komutları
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

# SeaweedFS (YENİ)
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/seaweedfs.yml \
  --limit seaweedfs \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Nginx API Gateway
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/gateway.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Domain leave (AD'den çıkarma — 23 Linux VM için)
ansible-playbook -i inventory/customers/zurich/hosts.yml \
                -i inventory/customers/zurich/k8s.yml \
  playbooks/domain-leave.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Hostname rename (inventory ile OS'ta senkron)
ansible-playbook -i inventory/customers/zurich/hosts.yml \
                -i inventory/customers/zurich/k8s.yml \
  playbooks/hostname-rename.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

---

## 6. Toplam Kaynak

| Metrik | Değer |
|--------|-------|
| Toplam vCPU | 244 |
| Toplam RAM | 896 GB |
| Toplam OS Disk | ~840 GB |
| Toplam /mnt/data | ~4.7 TB |
| Aktif Sunucu | 23 (Linux) = 22 SMP + 1 SeaweedFS |
| Kaldırıldı | ELK-02, ELK-03, SRE-01, DC-01 |
