# UAT VM Inventory

**Version:** 1.0 | **Tarih:** 2026-04-30 | **Ortam:** UAT | **DC:** Doruk Net

> **ESXi, vCenter, network/VLAN, VM standards** icin `SHARED-DORUK-DC.md`.
> **Uygulama/servis credential'lari** icin `UAT-ACCESS-v1.0.md`.
> Bu dosya sadece **VM envanteri + OS-level erisim** icindir.

---

## Adlandirma Standardi

- **VM Name (vCenter):** `UAT-X-{ROL}-{NUMARA}` (UPPERCASE)
- **OS Hostname:** `uat-x-{rol}-{numara}` (lowercase)
- **Suffix `-X`:** Doruk Net DC (vs `-Y` = Bulutistan)

Toplam **29 VM**: 6 K8s + 21 data layer + 2 APGW.

> **root SSH:** Tum VM'lerde KAPALI (`PermitRootLogin no` drop-in). Konsol (vCenter Web UI) hala root login destekler. SSH için `thor` user (NOPASSWD sudo + ed25519 key) kullanilir. root parolalari konsol/break-glass icin tabloda yer aliyor.

> **Vault mirror (Stage 3 part 2, 2026-05-01):** Tüm 29 VM'in root + thor password'leri `smp/infrastructure/vm_root/<hostname>` path'lerinde Vault'ta da var (operator referans + ileride rotation). Tablodaki plaintext aynı duruyor.

---

## 1. K8s Cluster Node'lari

> 3 master + 3 worker, kube-vip ARP HA (`10.111.109.10` → API server), Cilium+Hubble.

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|------|----------|----------|
| UAT-X-KUBM-01 | uat-x-kubm-01 | 10.111.109.11 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | control-plane,etcd | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-KUBM-02 | uat-x-kubm-02 | 10.111.109.12 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | control-plane,etcd | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-KUBM-03 | uat-x-kubm-03 | 10.111.109.13 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | control-plane,etcd | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-KUBW-01 | uat-x-kubw-01 | 10.111.109.14 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-KUBW-02 | uat-x-kubw-02 | 10.111.109.15 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-KUBW-03 | uat-x-kubw-03 | 10.111.109.16 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

---

## 2. Data Layer VM'leri

### 2.1 etcd (Patroni DCS)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-ETCD-01 | uat-x-etcd-01 | 10.111.109.18 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | etcd 3-node cluster (`:2379` :2380) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-ETCD-02 | uat-x-etcd-02 | 10.111.109.19 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | etcd member | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-ETCD-03 | uat-x-etcd-03 | 10.111.109.20 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | etcd member | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

### 2.2 PostgreSQL (Patroni HA — `smp-pg-uat`)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-PSQL-01 | uat-x-psql-01 | 10.111.109.24 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Patroni replica (`:5432`, REST `:8008`) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-PSQL-02 | uat-x-psql-02 | 10.111.109.25 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Patroni replica | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-PSQL-03 | uat-x-psql-03 | 10.111.109.26 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Patroni leader (mevcut) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

### 2.3 MongoDB ReplicaSet (`smp-rs-uat`, MongoDB 8.0.21)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-MONG-01 | uat-x-mong-01 | 10.111.109.21 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | MongoDB primary (`:27017`) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-MONG-02 | uat-x-mong-02 | 10.111.109.22 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | MongoDB secondary | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-MONG-03 | uat-x-mong-03 | 10.111.109.23 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | MongoDB secondary | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

### 2.4 Redis Sentinel (Redis 8.0.x)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-RDIS-01 | uat-x-rdis-01 | 10.111.109.27 | 2 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | Redis (`:6379`) + Sentinel (`:26379`) | `qQDomozOrGyTsOJAPt` | `<REDACTED — rotate>` |
| UAT-X-RDIS-02 | uat-x-rdis-02 | 10.111.109.28 | 2 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | Redis + Sentinel | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-RDIS-03 | uat-x-rdis-03 | 10.111.109.29 | 2 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | Redis + Sentinel | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

### 2.5 RabbitMQ Cluster (Khepri 4.2.5, vhost `smp_uat`)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-RBMQ-01 | uat-x-rbmq-01 | 10.111.109.30 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | RabbitMQ seed (`:5672 :5671 :15672`) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-RBMQ-02 | uat-x-rbmq-02 | 10.111.109.31 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | RabbitMQ cluster member | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-RBMQ-03 | uat-x-rbmq-03 | 10.111.109.32 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | RabbitMQ cluster member | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

### 2.6 SeaweedFS Distributed (S3-compatible, replication=001)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-SWFS-01 | uat-x-swfs-01 | 10.111.109.33 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Master (`:9333`)+Filer (`:8888`)+Volume (`:8080`)+S3 (`:8333`) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-SWFS-02 | uat-x-swfs-02 | 10.111.109.34 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Master+Filer+Volume+S3 | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-SWFS-03 | uat-x-swfs-03 | 10.111.109.35 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Master+Filer+Volume+S3 | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

### 2.7 Apache Spark Cluster (Spark 3.5.x)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-SPRK-01 | uat-x-sprk-01 | 10.111.109.36 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Spark master (`:7077 :8080 :18080`) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-SPRK-02 | uat-x-sprk-02 | 10.111.109.37 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Spark worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-SPRK-03 | uat-x-sprk-03 | 10.111.109.38 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Spark worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

---

## 3. API Gateway VM'leri

> Dual-NIC: 10.111.68.x (DMZ external) + 10.111.46.219 (keepalived VIP, internal). Nginx reverse proxy + vault-agent KV-mode cert auto-renewal.

| VM | OS Hostname | IP (DMZ) | VIP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor |
|----|-------------|----------|-----|------|-----|-----|--------|--------|----------|----------|
| UAT-X-APGW-01 | uat-x-apgw-01 | 10.111.68.83 | 10.111.46.219 (MASTER) | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Nginx + keepalived | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| UAT-X-APGW-02 | uat-x-apgw-02 | 10.111.68.84 | 10.111.46.219 (BACKUP) | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Nginx + keepalived | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

---

## 4. thor — SSH Access (UAT ortak)

Tüm 29 UAT VM'inde `thor` için NOPASSWD:ALL sudo + ed25519 key passwordless login. `odcinfra` kullanıcısı sudoers + home dir'inden silindi (vm-bootstrap.yml ile).

> **Not:** `root` SSH login **kapalı** (`PermitRootLogin no` drop-in `/etc/ssh/sshd_config.d/00-disable-root.conf`). Konsol (vCenter Web UI) üzerinden hala root login çalışır. `thor` ile `sudo su -` yapıldığında root kabuğu açılabilir (NOPASSWD).

- **Olusturma:** 2026-04-29
- **Algoritma:** ed25519
- **Comment:** `thor@uat-all`
- **Local path:** `~/.ssh/uat-thor` (private) + `~/.ssh/uat-thor.pub` (public)
- **sudo rule:** `/etc/sudoers.d/thor` → `thor ALL=(ALL) NOPASSWD:ALL`
- **Kullanim:** `ssh -i ~/.ssh/uat-thor thor@<ip>`

### Public Key

```
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINPYjyyVvFv57wt9Imo93XjEm32IwVl5j6BNmPtzaobm thor@uat-all
```

> Private key local'de (`~/.ssh/uat-thor`); repo'ya commit edilmedi.

---

## 5. Change Log

| Tarih | Versiyon | Degisiklik |
|-------|----------|------------|
| 2026-04-29 | v0.x | VM bootstrap (29 VM thor + per-host pwd + odcinfra cleanup + dnf+reboot). |
| 2026-04-30 | v1.0 | Tier 0-4 install tamamlandi. RKE2 + Vault HA + Data Layer (etcd, Patroni, MongoDB RS, Redis Sentinel, RBMQ Khepri, SeaweedFS, Spark) + APGW (vault-agent KV cert) + ArgoCD + smp-delivery child apps. nfs-csi → longhorn cleanup global. RBMQ + MongoDB + Nginx vendored RPM pattern. Tüm 29 VM SSH root + thor parolalari tabloda. |
