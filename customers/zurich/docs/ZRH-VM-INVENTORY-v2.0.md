# ZRH VM Inventory

**Version:** 2.0 | **Tarih:** 2026-04-22 | **Customer:** Zurich | **Ortam:** PROD | **DC:** Bulutistan (Y)

> **Hand-maintained** — `customer-docs` role tarafından YAZILMAZ (bkz. `customers/zurich/group_vars/all/main.yml` override).
> Uygulama / servis credential'ları icin `ZRH-ACCESS-v2.0.md` dosyasina bakiniz.
> Bu dosya sadece **VM envanteri + OS-level erisim** icindir.

---

## Adlandirma Standardi

- **VM Name (vCenter):** `ZRH-Y-{ROL}-{NUMARA}` (UPPERCASE)
- **OS Hostname:** `zrh-y-{rol}-{numara}` (lowercase)
- **Suffix `-Y`:** Bulutistan DC (vs `-X` = Doruk Net)
- **`<ROL>`** = 4 karakter (APGW, KUBM, KUBW, PSQL, MONG, RDIS, RBMQ, ETCD, SWFS)

> Müşteri AD kaldırıldı — Linux'lar `zurich.local` domain'inden `realm leave` ile çıkarıldı.

---

## Network

| Zone | CIDR | Açıklama |
|------|------|----------|
| DMZ | `10.12.9.0/24` | Nginx API Gateway (dışa açık, keepalived VIP `10.12.9.50`) |
| PROD | `192.168.74.0/24` | İç sunucular (K8s, data layer, SeaweedFS) |
| K8s Pod | `10.42.0.0/16` | Cilium (RKE2'de canal skip, Cilium helm deploy) |
| K8s Service | `10.43.0.0/16` | ClusterIP range |
| K8s VIP | `192.168.74.50` | kube-vip (control plane HA, `ens33`) |

**DNS:** 1.1.1.1 (Cloudflare) + 8.8.8.8 (Google) — domain-leave sonrası.
**VPN:** SSL VPN gerekli (customer provides).

---

## 1. K8s Cluster Node'lari

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|------|----------|----------|
| ZRH-Y-KUBM-01 | zrh-y-kubm-01 | 192.168.74.40 | 8 | 32 GB | 32G | 81G | Rocky 9.7 | control-plane,etcd | `E1JlGnxZVHERHSBV4p` | `gbTbxTX5A8cX3Z2Z9Y` |
| ZRH-Y-KUBM-02 | zrh-y-kubm-02 | 192.168.74.16 | 8 | 32 GB | 37G | 97G | Rocky 9.7 | control-plane,etcd | `OVAzvf8N9L1esVzOMd` | `IFzo4jbwHMTchobxDZ` |
| ZRH-Y-KUBM-03 | zrh-y-kubm-03 | 192.168.74.41 | 8 | 32 GB | 37G | 97G | Rocky 9.7 | control-plane,etcd | `K7fb7153a1285c4` | `Tcf4b81977f1479` |
| ZRH-Y-KUBW-01 | zrh-y-kubw-01 | 192.168.74.17 | 32 | 128 GB | 37G | 196G | Rocky 9.7 | worker | `lv80WzOEZpfJdCbOz0` | `5zGZ5L6OwSej2tvj7m` |
| ZRH-Y-KUBW-02 | zrh-y-kubw-02 | 192.168.74.18 | 32 | 128 GB | 37G | 196G | Rocky 9.7 | worker | `i60iffAAX4t58UXCgH` | `Dt0TKHrZl1biq4SuLv` |
| ZRH-Y-KUBW-03 | zrh-y-kubw-03 | 192.168.74.19 | 32 | 128 GB | 37G | 196G | Rocky 9.7 | worker | `eZSS8PNfTt2YeAJkNK` | `VCkElBTxn48e0QKhhi` |

**Control Plane VIP:** `192.168.74.50` (kube-vip, `ens33`)
**RKE2 data-dir:** `/mnt/data/rancher/rke2` (OS disk 37G yetersiz, data ayrı mount)

---

## 2. Data Layer VM'leri

### 2.1 PostgreSQL Patroni Cluster
| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|------|----------|----------|
| ZRH-Y-PSQL-01 | zrh-y-psql-01 | 192.168.74.20 | 16 | 96 GB | 37G | 983G | replica | `f8WLlBuaHJVCweNSmT` | `2Oq9FsxPLnv0idMfws` |
| ZRH-Y-PSQL-02 | zrh-y-psql-02 | 192.168.74.21 | 16 | 96 GB | 37G | 983G | **leader** | `t3f7sw4OadKcoAS0Ee` | `M0bpI7A01KJrgrRGLZ` |
| ZRH-Y-PSQL-03 | zrh-y-psql-03 | 192.168.74.22 | 16 | 96 GB | 37G | 983G | replica | `1WwtYZJnQ8eVxLEEJk` | `LU2vphV6JYYTta0v9t` |

> Patroni leader dinamik — `patronictl list` ile kontrol et. DCS: etcd (§2.6).
> Son reinit: 2026-04-21 (psql-01/03 WAL retention incident; bkz. ZRH-ACCESS §13).

### 2.2 MongoDB ReplicaSet (smp-rs-prod)
| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|------|----------|----------|
| ZRH-Y-MONG-01 | zrh-y-mong-01 | 192.168.74.23 | 16 | 64 GB | 37G | 196G | primary | `awLm7pX38djV27t1YU` | `FAfsbDIaxV94mbmSi1` |
| ZRH-Y-MONG-02 | zrh-y-mong-02 | 192.168.74.24 | 16 | 64 GB | 37G | 196G | secondary | `dhqNMhEbi1RLwUxJ7W` | `YN5NObbvhdMaNuedRO` |
| ZRH-Y-MONG-03 | zrh-y-mong-03 | 192.168.74.25 | 16 | 64 GB | 37G | 196G | secondary | `ODLSZ8B0HOuStgu4D4` | `z8zuQgCAim2wBYPHnO` |

### 2.3 Redis Sentinel (smp-redis)
| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|------|----------|----------|
| ZRH-Y-RDIS-01 | zrh-y-rdis-01 | 192.168.74.26 | 8 | 32 GB | 37G | 97G | master + sentinel | `AabcYR49sG7zGvDxtG` | `BfpEdaqSdezCAZ5yOE` |
| ZRH-Y-RDIS-02 | zrh-y-rdis-02 | 192.168.74.27 | 8 | 32 GB | 37G | 97G | slave + sentinel | `Gqf8ACTfEkLQbSAOMe` | `6eCV2xuIw4kfXWRhPR` |
| ZRH-Y-RDIS-03 | zrh-y-rdis-03 | 192.168.74.28 | 8 | 32 GB | 37G | 97G | slave + sentinel | `1sId9HmPNzBEdhxyTa` | `Zx4DsO5Lln7I6gUBol` |

### 2.4 RabbitMQ Cluster (smp-rmq-prod)
| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|------|----------|----------|
| ZRH-Y-RBMQ-01 | zrh-y-rbmq-01 | 192.168.74.29 | 8 | 32 GB | 37G | 196G | disc | `vr85jQuZh1cC3bnYCp` | `9Wav2kxEvncM3h5dQ1` |
| ZRH-Y-RBMQ-02 | zrh-y-rbmq-02 | 192.168.74.30 | 8 | 32 GB | 37G | 196G | disc | `P8YlZ9HiKT4qRc9xaH` | `a0sSsraAlbEcM3vhH5` |
| ZRH-Y-RBMQ-03 | zrh-y-rbmq-03 | 192.168.74.31 | 8 | 32 GB | 37G | 196G | disc | `XltdgZeAfbNDTiKw9f` | `lLrBj66nb48VLVfdvs` |

### 2.5 Etcd Cluster (Patroni DCS)
| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|----------|----------|
| ZRH-Y-ETCD-01 | zrh-y-etcd-01 | 192.168.74.32 | 8 | 16 GB | 37G | 97G | `GWlhhXYvMkGywgjYyN` | `7L6VDzlRAobOSBGbwf` |
| ZRH-Y-ETCD-02 | zrh-y-etcd-02 | 192.168.74.33 | 8 | 16 GB | 37G | 97G | `R03H2DELjXvQtGYESD` | `XLcvUK723CleVUcSe0` |
| ZRH-Y-ETCD-03 | zrh-y-etcd-03 | 192.168.74.34 | 8 | 16 GB | 37G | 97G | `Uw2t1DO0BK2eCDK83u` | `PGBreE6niwoZ2rBO8T` |

### 2.6 K8s Storage — Longhorn (distributed block)

NFS kaldırıldı (2026-04-20). K8s persistent storage için **Longhorn** standart:

- **Deploy:** `smp-helm/longhorn-chart` (umbrella, longhorn/longhorn 1.9.1)
- **Replica:** 3 (her worker'da bir replica)
- **StorageClass:** `longhorn` (default)
- **Data dir:** `/mnt/data/longhorn` (her worker'da)
- **UI NodePort:** 32088
- **Ayrı VM gerekmez** — her KUBW node'u kendi `/mnt/data` bölmesini Longhorn replica'sı olarak kullanır.

**Neden NFS değil:** Rocky 9 Secure Boot, DRBD kmod'unu reddetti (ELRepo DKMS module imzasız).
DRBD + Pacemaker A/P fizibil değildi; Longhorn userspace block ve kernel module gerektirmiyor.

### 2.7 SeaweedFS (S3-Compatible Object Storage)
| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|------|----------|----------|
| ZRH-Y-SWFS-01 | zrh-y-swfs-01 | 192.168.74.37 | 8 | 16 GB | 37G | 196G | master + volume + filer + s3 (single-node) | `JnjNZ24rih5jYPs3Ay` | `4pQ42epKT7PVrVoXKC` |

**Portlar:** Master 9333, Volume 8080, Filer 8888, **S3 8333** (SMP media uploads).
**Önceki rol:** Bu VM eski `ZRH-ELK-01` idi; ECK operator K8s'e geçince SeaweedFS'e dönüştürüldü.

### 2.8 HashiCorp Vault (K8s içi, `smp-secret` namespace)

Vault bir VM değil — K8s içinde HA Raft cluster (3 pod `vault-0/1/2`, StatefulSet, Longhorn PVC).
Full operational bilgi (root token, 5 unseal key, PKI engines, AppRole) **`ZRH-ACCESS-v2.0.md §7`**.

| Key | Value |
|-----|-------|
| Namespace | `smp-secret` |
| Pods | `vault-0`, `vault-1`, `vault-2` (Raft, active = `vault-0`) |
| Storage | Longhorn (`dataStorage: 10Gi`, `auditStorage: 5Gi`) |
| External URL | `http://192.168.74.50:30820` (NodePort, baked in `smp-helm/vault-chart`) |
| Internal URL | `vault.smp-secret.svc.cluster.local:8200` |
| Version | hashicorp/vault 1.21.2 |
| Unseal | `ansible-playbook -i customers/zurich/k8s.yml playbooks/vault-bootstrap.yml` veya `ZRH-ACCESS §7` unseal script |
| ansible-vault encrypted copy | `customers/zurich/group_vars/all/vault.yml` → `vault_root_token`, `vault_unseal_keys[]` |

---

## 3. DMZ — Nginx API Gateway

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|------|----------|----------|
| ZRH-Y-APGW-01 | zrh-y-apgw-01 | 10.12.9.10 | 4 | 8 GB | 37G | 97G | active | `t6Viw16YZJWCc4y0wP` | `PxxeYUyIyRvh0CI70p` |
| ZRH-Y-APGW-02 | zrh-y-apgw-02 | 10.12.9.11 | 4 | 8 GB | 37G | 97G | passive | `4VRHyoCK5VfA0qNJjb` | `mJziltUlVBNBvm4qBc` |

**VIP:** `10.12.9.50` (keepalived active/passive, `ens33`).
**Public NAT:** customer-side, `<customer-domain>` kayıtları APGW VIP'ine çözülür.

---

## 4. Kullanımdan Kaldırılanlar

| Önceki Hostname | IP | Durum | Neden |
|-----------------|-----|-------|-------|
| ~~ZRH-ELK-01~~ | 192.168.74.37 | → `ZRH-Y-SWFS-01` | SeaweedFS olarak yeniden tanımlandı |
| ~~ZRH-ELK-02~~ | 192.168.74.38 | Kaldırılacak | ECK operator K8s'te (smp-observability) |
| ~~ZRH-ELK-03~~ | 192.168.74.39 | Kaldırılacak | ECK operator K8s'te |
| ~~ZRH-SRE-01~~ | 192.168.74.36 | Kaldırılacak | smp-sre namespace'i K8s'te |
| ~~ZRH-Y-NFSS-01~~ | 192.168.74.35 | Kaldırıldı (2026-04-20) | K8s storage Longhorn'a geçti |
| ~~ZRH-Y-NFSS-02~~ | 192.168.74.36 | Kaldırıldı (2026-04-20) | NFS HA (DRBD) Secure Boot ile çalışmadı |
| ~~ZRH-DC-01~~ | 192.168.74.10 | Kaldırıldı | Müşteri AD yok — Linux'lar domain-leave |

---

## 5. OS / Kernel

- **OS:** Rocky Linux 9.7 (Blue Onyx)
- **Kernel:** 5.14.0-611.47.1.el9_7.x86_64
- **Containerd:** 2.2.2-k3s1 (RKE2-bundled, K8s node'larda)
- **Swap:** K8s node'larda kapalı
- **SELinux:** Permissive
- **Chrony:** Active (NTP)
- **Firewall:** Firewalld aktif; K8s pod/service CIDR trusted zone'da
- **Domain:** Linux'lar `zurich.local`'den çıkarıldı (`realm leave`)

---

## 6. SSH Erişim

### thor (Günlük ops)
```
User:        thor
SSH key:     ~/.ssh/zurich_thor
Sudo:        NOPASSWD ALL (via /etc/sudoers.d/thor)
```
```bash
ssh -i ~/.ssh/zurich_thor thor@<ip>
ssh -i ~/.ssh/zurich_thor thor@<ip> "sudo <command>"
```

### root (Break-glass — password yukarıdaki tablolarda, hem tabloda hem encrypted host_vars'ta)
```
User:        root
SSH key:     ~/.ssh/zurich_rsa (smp-zurich-admin)
Password:    per-VM unique (yukarıdaki tablolar)
Encrypted:   customers/zurich/host_vars/<hostname>.yml
               → vault_host_root_password, vault_host_thor_password
```
```bash
ssh -i ~/.ssh/zurich_rsa root@<ip>
```

### Domain admin (historical — realm leave için kullanıldı, AD devre dışı)
```
User:        devops@zurich.local
Password:    Master.23   (vault.yml → vault_ad_leave_password)
Kullanım:    realm leave --user=devops zurich.local
```

---

## 7. Ansible Inventory

```
customers/zurich/
├── data.yml         # Data layer   (etcd/psql/mong/rdis/rbmq/swfs)
├── k8s.yml          # K8s cluster  (kubm/kubw)
├── apigateway.yml   # DMZ Nginx    (apgw)
├── host_vars/       # Per-VM root/thor passwords (ansible-vault encrypted)
└── group_vars/
    ├── all/
    │   ├── main.yml    # Non-sensitive (DNS, timezone, TLS, HA flags, rancher)
    │   └── vault.yml   # ansible-vault encrypted (passwords, tokens, unseal keys, SMP creds)
    └── nginx.yml       # APGW override (cert_provider=static, VIP)
```

### Deploy komutları
```bash
# K8s cluster
ansible-playbook -i customers/zurich/k8s.yml playbooks/kubernetes.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Data layer (etcd + PSQL + MONG + RDIS + RBMQ + SWFS)
ansible-playbook -i customers/zurich/data.yml playbooks/site.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Patroni tekrar deploy (örn. wal_keep_size değişikliği sonrası)
ansible-playbook -i customers/zurich/data.yml playbooks/sql.yml \
  --tags postgresql --limit postgresql \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Vault-certificates (PKI'dan cert issue) — data katmanında rotation için
ansible-playbook -i customers/zurich/data.yml playbooks/certificates.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Nginx API Gateway
ansible-playbook -i customers/zurich/apigateway.yml playbooks/apigateway.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass

# Vault bootstrap (K8s içi Vault — init + unseal + PKI + AppRole)
ansible-playbook -i customers/zurich/k8s.yml playbooks/vault-bootstrap.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

---

## 8. Toplam Kaynak (aktif)

| Metrik | Değer |
|--------|-------|
| Toplam VM | 23 aktif |
| Toplam vCPU | 244 |
| Toplam RAM | 896 GB |
| Toplam OS Disk | ~840 GB |
| Toplam /mnt/data | ~4.7 TB |

Aktif sayı = 3 KUBM + 3 KUBW + 3 PSQL + 3 MONG + 3 RDIS + 3 RBMQ + 3 ETCD + 1 SWFS + 2 APGW = **24** (kubm-03 dahil; apgw dahil).
