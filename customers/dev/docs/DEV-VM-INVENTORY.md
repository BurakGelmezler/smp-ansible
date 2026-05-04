# DEV VM Inventory

**Version:** 1.0 | **Tarih:** 2026-04-17 | **Ortam:** DEV | **DC:** Doruk Net | **ESXi:** 10.111.109.82 + 83

> **ESXi, vCenter, network/VLAN, VM standards** icin `SHARED-DORUK-DC.md` dosyasina bakiniz.
> **Uygulama/servis credential'lari** icin `DEV-ACCESS-v1.0.md` dosyasina bakiniz.
> Bu dosya sadece **VM envanteri + OS-level erisim** icindir.

---

## Adlandirma Standardi

- **VM Name (vCenter):** `DEV-X-{ROL}-{NUMARA}` (UPPERCASE)
- **OS Hostname:** `dev-x-{rol}-{numara}` (lowercase)
- **Suffix `-X`:** Doruk Net DC (vs `-Y` = Bulutistan)

---

## 1. K8s Cluster Node'lari

> **Vault mirror (canonical source — `playbooks/vault-seed-hierarchy.yml` ile otomatik seed):** Tüm 22 DEV VM'in root + thor password'leri `smp/infrastructure/vm_root/<hostname>` path'lerinde, thor SSH key'i (public + private + fingerprint + sudo_rule) `smp/infrastructure/ssh_keys/thor` path'inde. Stage 4 (sonraki MR) ile bu MD'deki plaintext kolonları kaldırılacak — tek source of truth Vault olacak.

| VM | OS Hostname | IP | vCPU | RAM | Disk | OS | Kernel | Role | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|------|-----|--------|------|----------|----------|------|
| DEV-X-KUBM-01 | dev-x-kubm-01 | 10.111.46.60 | 4 | 16 GB | 70 GB | Rocky 9.7 | 5.14.0-611.47.1 | master | `Lm4kTz7wRn9xPv3B` | `hmDyLpISNjoexNx2POM5` | 83 |
| DEV-X-KUBW-01 | dev-x-kubw-01 | 10.111.46.61 | 32 | 64 GB | 70 GB | Rocky 9.7 | 5.14.0-611.47.1 | worker | `Rx7nTz4kWp9mLv3B` | `sDwDJIXAfAVi5I7zDxlO` | 83 |
| DEV-X-KUBW-02 | dev-x-kubw-02 | 10.111.46.62 | 32 | 64 GB | 70 GB | Rocky 9.7 | 5.14.0-611.47.1 | worker | `Tn9mLz4wRk7nPv3B` | `Km7nWz3rTp8xLv4B` | 83 |
| DEV-X-KUBW-03 | dev-x-kubw-03 | 10.111.46.63 | 32 | 64 GB | 70 GB | Rocky 9.7 | 5.14.0-611.47.1 | worker | `Vk4mTz7nRx9wLv3B` | `Np8mWz3kTp7rLv4B` | 83 |

---

## 2. Data Layer VM'leri

### 2.1 SQL Databases

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-MSQL-01 | dev-x-msql-01 | 10.111.46.104 | 1 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | MSSQL (:1433) | `Odc123456!` | `m9oWN0mzrihYZoxD2FxB` | 83 |
| DEV-X-PSQL-01 | dev-x-psql-01 | 10.111.46.105 | 2 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | PostgreSQL (:5432) | `Rn9kTz4wLx7mPv3B` | `Vk7mWz3nTp8xLv4B` | 83 |
| DEV-X-ORCL-01 | dev-x-orcl-01 | 10.111.46.106 | 1 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | Oracle (:1521) | `Bm4kTz7wRn9xLv3B` | `Kp8mWz3nTp7rLv4B` | 83 |

### 2.2 NoSQL / Document

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-MONG-01 | dev-x-mong-01 | 10.111.46.101 | 16 | 16 GB | Rocky 9.7 | 5.14.0-611.47.1 | MongoDB (:27017) | `Km4nTz7wRx9pLv3B` | `Hp3mWz8nTp7kLv4B` | 83 |

### 2.3 Cache / In-Memory

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-RDIS-01 | dev-x-rdis-01 | 10.111.46.102 | 16 | 32 GB | Rocky 9.7 | 5.14.0-611.47.1 | Redis (:6379) | `Wn7kTz4rLx9mPv3B` | `Rk8mTz3wNp7xLv4B` | 83 |
| DEV-X-DRGF-01 | dev-x-drgf-01 | 10.111.46.121 | 16 | 32 GB | Rocky 9.7 | 5.14.0-611.47.1 | Dragonfly (shared, :6379) | `Bm8tLx6wRn3kVz9P` | `Wk4mRz8nTp3xLv7H` | 82 |

### 2.4 Messaging / Queue

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-RBMQ-01 | dev-x-rbmq-01 | 10.111.46.103 | 8 | 16 GB | Rocky 9.7 | 5.14.0-611.47.1 | RabbitMQ (:5672 :5671 :15672) | `Tx4mLz9nWp7kRv3B` | `Lk3nWz8rTp9mLv4B` | 83 |
| DEV-X-IBMQ-01 | dev-x-ibmq-01 | 10.111.46.107 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.47.1 | IBM MQ 9.4.5 (:1414 :9443) | `Tm7kWz4nRx9pLv3B` | `Rk8mNz3wTp7xLv4B` | 83 |
| DEV-X-KFKA-01 | dev-x-kfka-01 | 10.111.46.108 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | Kafka + UI (:9092 :9093 :8080, KRaft, TLS) | `Vk9mTz4nWx7rLp3B` | `Hm3kWz8nTp7xRv4B` | 83 |

### 2.5 Object Storage / File

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-SWFS-01 | dev-x-swfs-01 | 10.111.46.120 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | SeaweedFS S3 (:9333 :8333 :8888) | `sm2027dev99` | `Eosxmuxxxl5FlaELvelp` | 83 |
| DEV-X-SFTP-01 | dev-x-sftp-01 | 10.111.68.81 | 1 | 4 GB | Rocky 9.7 | 5.14.0-611.47.1 | SFTP (:22) | `Hn4kTz7wRm9xLv3B` | `Rk7mWz3nTp9xLv4B` | 83 |

### 2.6 Analytics / ML

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-CLCH-01 | dev-x-clch-01 | 10.111.46.111 | 8 | 16 GB | Rocky 9.7 | 5.14.0-611.47.1 | ClickHouse 26.3.4 LTS (:9000 :8123 :9363) | `Bn6kTz3wLx8pMv7R` | `Wp4mRz8nTk3xLv9H` | 83 |
| DEV-X-SPRK-01 | dev-x-sprk-01 | 10.111.46.110 | 8 | 32 GB | Rocky 9.7 | 5.14.0-611.47.1 | Apache Spark 3.5.8 (:7077 :8080 :18080) | `Rx7nLp3wTm9kVz4B` | `Kw9nTz4rLp7xMv3B` | 83 |

---

## 3. Altyapi / Gateway VM'leri

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-APGW-01 | dev-x-apgw-01 | 10.111.68.82 | 2 | 4 GB | Rocky 9.7 | 5.14.0-611.47.1 | API Gateway (Nginx, reverse proxy, TLS) | `Kv7nWx3rTp9mLz4B` | `Np7kTz3wRm9xLv4B` | 82 |

---

## 4. Ansible VM'leri

Yeni nesil Rocky 9.7 Ansible runner sunuculari. Eski ATST-01..04 (CentOS 9) silinip 2026-04-19'da ayni IP'lerde temiz Rocky 9.7 kurulumu yapildi. Tam hardening uygulandi: thor NOPASSWD sudo + `dev-thor` ed25519 key + root SSH kapali + SELinux permissive + chronyd + firewalld (SSH open) + open-vm-tools + en son kernel.

| VM | OS Hostname | IP | vCPU | RAM | OS | Kernel | Servis | SSH root | SSH thor | ESXi |
|----|-------------|-----|------|-----|-----|--------|--------|----------|----------|------|
| DEV-X-ANSB-01 | dev-x-ansb-01 | 10.111.46.140 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | Ansible Runner 1 | `Bm9kTp4wLx7rVz3B` | `Zx7mTp4nWk9rLv3B` | 82 |
| DEV-X-ANSB-02 | dev-x-ansb-02 | 10.111.46.141 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | Ansible Runner 2 | `Np3mTz8wRk7xLv4B` | `Rn8kWp3mTx7rLv4B` | 82 |
| DEV-X-ANSB-03 | dev-x-ansb-03 | 10.111.46.142 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | Ansible Runner 3 | `Wk7mTx4nLp9rVz3B` | `Lk4mTx9nWp7rKv3B` | 82 |
| DEV-X-ANSB-04 | dev-x-ansb-04 | 10.111.46.143 | 4 | 8 GB | Rocky 9.7 | 5.14.0-611.47.1 | Ansible Runner 4 | `Kp8mTz3wNr7xLv4B` | `Vk3mTn7xWp9rLv4B` | 82 |

---

## 5. thor — SSH Access (DEV ortak)

Tüm 23 DEV VM'inde `thor` için NOPASSWD:ALL sudo yetkisi var ve aşağıdaki ed25519 key ile passwordless login yapılabilir. `odcinfra` kullanıcısı sudoers'dan çıkartıldı (VM'lerin çoğunda kullanıcı zaten yoktu).

> **Not:** `root` icin SSH login **kapatildi** (`PermitRootLogin no` — drop-in `/etc/ssh/sshd_config.d/00-disable-root.conf` veya `/10-disable-root.conf`). `root` parolalari hala yukarida listelendi cunku:
> - Konsol (VMware Web UI / iKVM) uzerinden hala root login calisir.
> - `thor` ile `sudo su -` yapildiginda root kabugu acilabilir (parolasiz, NOPASSWD:ALL).
> Ayrica 6 VM'de varsayilan `/etc/ssh/sshd_config.d/01-permitrootlogin.conf` (PermitRootLogin yes) devre disi birakildi (`.disabled.<timestamp>` olarak yedeklendi).

- **Olusturma:** 2026-04-17
- **Algoritma:** ed25519
- **Comment:** `thor@dev-all`
- **Fingerprint:** `SHA256:37TXrutGUaRoPK/rymNmS+xM0ZEW4jzHEEmSsG+HATo`
- **Local path:** `~/.ssh/dev-thor` (private) + `~/.ssh/dev-thor.pub` (public)
- **sudo rule:** `/etc/sudoers.d/thor` → `thor ALL=(ALL) NOPASSWD:ALL`
- **Kullanim:** `ssh -i ~/.ssh/dev-thor thor@<ip>`

### Public Key

```
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFXBnd/uv2S5jUJLdqTnzJvOJPlrb1fX6BPLdzo5ijme thor@dev-all
```

### Private Key

```
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
QyNTUxOQAAACBVwZ3f7r9kuY1CS3ak58ybziT5a29X1+gTy3c6OYo5ngAAAJC93tkYvd7Z
GAAAAAtzc2gtZWQyNTUxOQAAACBVwZ3f7r9kuY1CS3ak58ybziT5a29X1+gTy3c6OYo5ng
AAAEBTH1jwAapD5LN7OeJPqpbj+azdQSPriZHcv5h9qZcTj1XBnd/uv2S5jUJLdqTnzJvO
JPlrb1fX6BPLdzo5ijmeAAAADHRob3JAZGV2LWFsbAE=
-----END OPENSSH PRIVATE KEY-----
```

---

## 6. Change Log

| Tarih | Versiyon | Degisiklik |
|-------|----------|------------|
| 2026-04-17 | v1.0 | Ilk surum. |
| 2026-04-17 | v1.1 | thor NOPASSWD:ALL sudo + ortak ed25519 SSH key tum 19 DEV VM'ine dagitildi. `odcinfra` sudoers'dan cikartildi. 4 VM'de thor parolasi reset edildi (KUBM-01, KUBW-01, MSQL-01, SWFS-01). MSQL-01 ve SWFS-01'de thor kullanicisi yaratildi. |
| 2026-04-17 | v1.2 | Ansible Test VM'leri (DEV-X-ATST-01..04, 10.111.46.140-143) envantere eklendi ve ayni thor hardening uygulandi. Toplam 23 DEV VM. |
| 2026-04-17 | v1.3 | Tum 23 DEV VM'inde root SSH login kapatildi (`PermitRootLogin no`, drop-in `/etc/ssh/sshd_config.d/00-disable-root.conf`). 6 VM'de override eden `01-permitrootlogin.conf` devre disi birakildi. root parolalari konsol erisimi icin korundu. |
| 2026-04-18 | v1.4 | **Kernel/OS update rolling:** 20 aktif VM'de dnf update + reboot yapildi. Tum VM'ler Rocky 9.7, hepsi kernel 5.14.0-611.47.1. 2 VM Rocky 9.5->9.7 major upgrade (SWFS-01, NFSS-01, snapshot alindi). K8s cluster v1.35.2->v1.35.3+rke2r3 rolling (drain/uncordon), eski `smstg-kubwXX` node'lari silindi; K8s hostname'leri `dev-x-kubw-XX` oldu. Tablolara **Kernel** kolonu eklendi. ATST-01/02/03 vCenter'dan silindigi icin envanterden cikarildi. |
| 2026-04-18 | v1.5 | **Post-update artiklar cozuldu:** PSQL-01'de EOL olan `pgdg13` repo disable edildi (HTTP 410) -> sonrasinda kernel 611.13.1 -> 611.47.1 guncellendi. MSQL-01'de msodbcsql18/mssql-tools18 18.6.1 -> 18.6.2 (script(1) ile PTY allocate edilerek PREIN scriptlet /dev/tty sorunu cozuldu). RDIS-01'de Redis repo bogus obsolete metadata (yukluu 8.6.2'yi eski 8.0.x ile degistirmeye calisiyordu) `exclude=redis*` ile susturuldu. APGW-01'de DNS-bloklu `docker-ce.repo` + `nginx-mainline.repo` dosyalari silindi (paketler duruyor, Docker 29.2.0 aktif). |
| 2026-04-17 | v1.3 | DEV-X-ORCL-01'e Oracle 23ai Free ansible ile temiz kuruldu (TCP:1521 + TCPS:1522, Wallet `/opt/oracle/wallet`, SYS/SYSTEM: `DevOracle2027!`). DEV-X-IBMQ-01'e IBM MQ 9.4.5 ansible ile temiz kuruldu (1414 + 9443 mqweb, QM `SMP.QM`, TLS keystore `.kdb`, admin `mqadmin/mqadmin`). MSSQL SA parolasi tespit edildi (`TestMssql2026!Str0ng`). |
| 2026-04-17 | v1.4 | Queue katmani kaynak dengelemesi: RBMQ 4c/8G → **8c/16G** (en cok kullanilan, prod-like), KFKA 16c/16G → **4c/8G** (test), IBMQ 1c/8G → **2c/4G** (test). Kafka podman container'i silindi, ansible ile native kurulum + Vault PKI TLS listener (9093). |
| 2026-04-19 | v1.6 | Eski ATST (CentOS 9, 4 VM) silinip ayni IP'lerde (10.111.46.140-143) temiz Rocky 9.7 kurulumu yapildi ve **DEV-X-ANSB-01..04** olarak adlandirildi. Yeni hostname, thor NOPASSWD sudo + dev-thor ed25519 key, root SSH kapali, per-VM unique root + thor parolalari, SELinux permissive, chronyd + firewalld (SSH open) + open-vm-tools, kernel 5.14.0-611.47.1. Toplam 22 DEV VM (NFS-01 kaldırıldı, K8s in-cluster Longhorn kullanılıyor). |
| 2026-05-04 | v1.7 | **Vault seed otomasyonu**: `playbooks/vault-seed-hierarchy.yml` `infrastructure/` kategorisini destekleyecek şekilde genişletildi — 22 VM root/thor pwd `smp/infrastructure/vm_root/<host>` ve thor SSH key `smp/infrastructure/ssh_keys/thor` path'lerine idempotent seed edilir. customer `group_vars/all/vault-seed.yml` içinde `vault_seed_infrastructure_vm_root` ve `vault_seed_infrastructure_ssh_keys` dict'leri tanımlı. |
