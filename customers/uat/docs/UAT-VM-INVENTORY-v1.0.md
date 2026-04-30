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

---

## 1. K8s Cluster Node'lari

> 3 master + 3 worker, kube-vip ARP HA (`10.111.109.10` → API server).

| VM | OS Hostname | IP | vCPU | RAM | Disk | OS | Kernel | Role |
|----|-------------|-----|------|-----|------|-----|--------|------|
| UAT-X-KUBM-01 | uat-x-kubm-01 | 10.111.109.11 | 4 | 8 GB | 70 GB | Rocky 9.7 | 5.14.0-611.49.1 | control-plane,etcd |
| UAT-X-KUBM-02 | uat-x-kubm-02 | 10.111.109.12 | 4 | 8 GB | 70 GB | Rocky 9.7 | 5.14.0-611.49.1 | control-plane,etcd |
| UAT-X-KUBM-03 | uat-x-kubm-03 | 10.111.109.13 | 4 | 8 GB | 70 GB | Rocky 9.7 | 5.14.0-611.49.1 | control-plane,etcd |
| UAT-X-KUBW-01 | uat-x-kubw-01 | 10.111.109.14 | 4 | 16 GB | 70 GB | Rocky 9.7 | 5.14.0-611.49.1 | worker |
| UAT-X-KUBW-02 | uat-x-kubw-02 | 10.111.109.15 | 4 | 16 GB | 70 GB | Rocky 9.7 | 5.14.0-611.49.1 | worker |
| UAT-X-KUBW-03 | uat-x-kubw-03 | 10.111.109.16 | 4 | 16 GB | 70 GB | Rocky 9.7 | 5.14.0-611.49.1 | worker |

> Root + thor parolalari host_vars'ta encrypted (`customers/uat/host_vars/<host>.yml::vault_host_root_password / vault_host_thor_password`).

---

## 2. Data Layer VM'leri

### 2.1 etcd (Patroni DCS)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-ETCD-01 | uat-x-etcd-01 | 10.111.109.18 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | etcd 3-node cluster |
| UAT-X-ETCD-02 | uat-x-etcd-02 | 10.111.109.19 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | etcd member |
| UAT-X-ETCD-03 | uat-x-etcd-03 | 10.111.109.20 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | etcd member |

### 2.2 PostgreSQL (Patroni HA)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-PSQL-01 | uat-x-psql-01 | 10.111.109.24 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Patroni replica (`smp-pg-uat`) |
| UAT-X-PSQL-02 | uat-x-psql-02 | 10.111.109.25 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Patroni replica |
| UAT-X-PSQL-03 | uat-x-psql-03 | 10.111.109.26 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Patroni leader (mevcut) |

### 2.3 MongoDB ReplicaSet (`smp-rs-uat`)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-MONG-01 | uat-x-mong-01 | 10.111.109.21 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | MongoDB primary 8.0.21 |
| UAT-X-MONG-02 | uat-x-mong-02 | 10.111.109.22 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | MongoDB secondary |
| UAT-X-MONG-03 | uat-x-mong-03 | 10.111.109.23 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | MongoDB secondary |

### 2.4 Redis Sentinel

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-RDIS-01 | uat-x-rdis-01 | 10.111.109.27 | 2 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | Redis 8.0.x + Sentinel |
| UAT-X-RDIS-02 | uat-x-rdis-02 | 10.111.109.28 | 2 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | Redis + Sentinel |
| UAT-X-RDIS-03 | uat-x-rdis-03 | 10.111.109.29 | 2 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | Redis + Sentinel |

### 2.5 RabbitMQ Cluster (Khepri 4.2.5)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-RBMQ-01 | uat-x-rbmq-01 | 10.111.109.30 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | RabbitMQ seed (vhost `smp_uat`) |
| UAT-X-RBMQ-02 | uat-x-rbmq-02 | 10.111.109.31 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | RabbitMQ cluster member |
| UAT-X-RBMQ-03 | uat-x-rbmq-03 | 10.111.109.32 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.49.1 | RabbitMQ cluster member |

### 2.6 SeaweedFS Distributed (S3-compatible)

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-SWFS-01 | uat-x-swfs-01 | 10.111.109.33 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Master+Filer+Volume+S3 (replication=001) |
| UAT-X-SWFS-02 | uat-x-swfs-02 | 10.111.109.34 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Master+Filer+Volume+S3 |
| UAT-X-SWFS-03 | uat-x-swfs-03 | 10.111.109.35 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Master+Filer+Volume+S3 |

### 2.7 Apache Spark Cluster

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-SPRK-01 | uat-x-sprk-01 | 10.111.109.36 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Spark master (:7077, :8080) |
| UAT-X-SPRK-02 | uat-x-sprk-02 | 10.111.109.37 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Spark worker |
| UAT-X-SPRK-03 | uat-x-sprk-03 | 10.111.109.38 | 4 | 16 GB | Rocky 9.7 | 5.14.0-611.49.1 | Spark worker |

---

## 3. API Gateway VM'leri

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis |
|----|-------------|-----|------|-----|-----|--------|--------|
| UAT-X-APGW-01 | uat-x-apgw-01 | 10.111.68.83 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Nginx + keepalived MASTER (VIP `10.111.46.219`) |
| UAT-X-APGW-02 | uat-x-apgw-02 | 10.111.68.84 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.49.1 | Nginx + keepalived BACKUP |

> APGW dual-NIC: 10.111.68.x (DMZ external) + 10.111.46.x (internal, K8s ingress). VIP `10.111.46.219` internal NIC üzerinde.

---

## 4. thor — SSH Access (UAT ortak)

Tüm 29 UAT VM'inde `thor` için NOPASSWD:ALL sudo + ed25519 key passwordless login. `odcinfra` kullanıcısı sudoers'dan ve home dir'inden silindi (vm-bootstrap.yml ile).

> **Not:** `root` SSH login **kapalı** (`PermitRootLogin no` drop-in). Konsol (vCenter Web UI) üzerinden hala root login çalışır. `thor` ile `sudo su -` yapıldığında root kabuğu açılabilir (NOPASSWD).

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
| 2026-04-30 | v1.0 | Tier 0-4 install tamamlandi. RKE2 + Vault HA + Data Layer (etcd, Patroni, MongoDB RS, Redis Sentinel, RBMQ Khepri, SeaweedFS, Spark) + APGW (vault-agent KV cert) + ArgoCD + smp-delivery child apps. nfs-csi → longhorn cleanup global. RBMQ + MongoDB + Nginx vendored RPM pattern (yum_repository PRIVATE-TOKEN bug fix). |
