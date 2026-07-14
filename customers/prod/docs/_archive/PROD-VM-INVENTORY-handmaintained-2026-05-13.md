# SmartMessage PROD — VM Inventory & OS-level Access

**Version:** 1.2 | **Tarih:** 2026-05-01 | **Ortam:** PROD | **DC:** Bulutistan (Y)

> **Hand-maintained** — bu dosya `customer-docs` role tarafından yazılmaz (override `customers/prod/group_vars/all/main.yml`).
> Servis/uygulama credential'ları için `PROD-ACCESS-v1.0.md`'a bakınız.
> Bu dosya sadece **VM envanteri + OS-level erişim** içindir.
>
> **Vault mirror (Stage 3 part 2, 2026-05-01):** Tüm 13 VM'in root + thor password'leri `smp/infrastructure/vm_root/<hostname>` path'lerinde PROD Vault'ta da var (operator referans + ileride rotation).

---

## Scope (kullanıcı kararı 2026-05-01)

Bu repo + bu kurulum **yalnızca** aşağıdaki 13 VM'i yönetir:

| Grup | Sayı | IP'ler | Hostnames |
|------|------|--------|-----------|
| APGW (DMZ) | 2 | 10.135.9.50, 10.135.9.51 | prd-y-apgw-01/02 |
| SeaweedFS | 3 | 10.51.165.184-186 | prd-y-swfs-01/02/03 |
| K8s | 8 | 10.51.165.161/162/163/164/165/166/168/169 | prd-y-kubm-01/02/03 + kubw-01/02/03/04/05 |
| **TOPLAM** | **13** | | |

Bu listede olmayan hiçbir VM'e dokunulmaz, hiçbir komut (read-only dahil) çalıştırılmaz. Data katmanı ve diğer mevcut altyapı bu repo'nun kapsamında değil.

---

---

## Adlandırma Standardı

- **VM Name (vCenter):** `PRD-Y-{ROL}-{NUMARA}` (UPPERCASE)
- **OS Hostname:** `prd-y-{rol}-{numara}` (lowercase)
- **Suffix `-Y`:** Bulutistan DC (`-X` = Doruk Net)
- **`<ROL>`** = 4 karakter (APGW, KUBM, KUBW, SWFS, SPRK)

---

## Network

| Zone | CIDR | Açıklama |
|------|------|----------|
| DMZ | `10.135.9.0/24` | Nginx API Gateway (dışa açık, public LB `45.145.21.168`) |
| PROD | `10.51.165.0/24` | İç sunucular (K8s, SeaweedFS, Spark) |
| K8s Pod | `10.42.0.0/16` | Cilium (eBPF, kubeProxy replaced) |
| K8s Service | `10.43.0.0/16` | ClusterIP range |
| K8s VIP | `10.51.165.160` | kube-vip (control plane HA, `ens192`) — Tier 1'de aktif |
| Public LB | `45.145.21.168` | Yukarı seviye L4 LB (80/443 + 25/465/587 → APGW) |

**DNS (PROD subnet, 10.51.165.x):** `10.51.165.30` + search `smartmessage.com`.
**DNS (DMZ subnet, 10.135.9.x):** `1.1.1.1` + `8.8.8.8` (internal DNS yok).

---

## 0. Ansible-Vault Password

```
Password: <REDACTED — rotate>
File:     ~/.config/ansible/prod-vault-pass (operator Mac, chmod 600)
```

Encrypted dosyaları görüntüle:
```bash
ansible-vault view customers/prod/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/prod-vault-pass

ansible-vault view customers/prod/host_vars/prd-y-apgw-01.yml \
  --vault-password-file=~/.config/ansible/prod-vault-pass
```

## 0.1. thor SSH Key

```
Private:    ~/.ssh/prod-thor          (ed25519, mode 600)
Public:     ~/.ssh/prod-thor.pub
Pubkey:     ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF0HtE7jcgMPmB/oqyjwF9Hkud2OIl0R7MjvVB5gVzDT prod-thor@smartmessage
Fingerprint: SHA256:WjfwOZlH1iZTpRI2uM+rtXzzkRgVi7Iy3fCgyhCOW4I
```

`vm-bootstrap` bu public key'i her VM'in `/home/thor/.ssh/authorized_keys`'ine push eder. Sonraki çalıştırmalar `thor` user + key + NOPASSWD sudo ile gelir; root SSH kapatılır (`PermitRootLogin no`).

---

## 1. K8s Cluster Node'ları (3 master + 5 worker)

Bulutistan 2026-05-01'de tüm K8s root pwd'lerini `Prd@12Odc2026rAssa!!`'ye standardize etti (8 node'dan 7'si OK; **kubw-01 / .163** hâlâ reddediyor — Bulutistan'dan tekrar reset bekleniyor).

Mevcut OS hostname'lerinin **5'i UPPERCASE** + 1'i `prd-y-kwrk-05` (kwrk → kubw rename gerekli). vm-bootstrap sonrası `playbooks/hostname-rename.yml` ile lowercase + standart isimlere alınacak.

| VM Adı | Hedef OS Hostname | Mevcut OS Hostname | IP | vCPU | RAM | Role | SSH root (post-bootstrap) | SSH thor (post-bootstrap) |
|--------|--------------------|---------------------|-----|------|-----|------|---------------------------|---------------------------|
| PRD-Y-KUBM-01 | prd-y-kubm-01 | PRD-Y-KUBM-01 | 10.51.165.161 | 4  | 16 GB | master,etcd | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-KUBM-02 | prd-y-kubm-02 | PRD-Y-KUBM-02 | 10.51.165.162 | 4  | 16 GB | master,etcd | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-KUBM-03 | prd-y-kubm-03 | prd-y-kubm-03 (OK) | 10.51.165.168 | 4  | 16 GB | master,etcd | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-KUBW-01 | prd-y-kubw-01 | PRD-Y-KUBW-01 | 10.51.165.163 | 16 | 64 GB | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-KUBW-02 | prd-y-kubw-02 | PRD-Y-KUBW-02 | 10.51.165.164 | 16 | 64 GB | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-KUBW-03 | prd-y-kubw-03 | PRD-Y-KUBW-03 | 10.51.165.165 | 16 | 64 GB | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-KUBW-04 ✅ | prd-y-kubw-04 | prd-y-kubw-04 (reprovisioned 2026-05-02) | 10.51.165.166 | 16 | 64 GB | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-KUBW-05 | prd-y-kubw-05 | prd-y-kwrk-05 | 10.51.165.169 | 16 | 64 GB | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

> Post-bootstrap pwd'ler `host_vars/<host>.yml`'da vault-encrypted. Geçici kurulum pwd'si: `Prd@12Odc2026rAssa!!`.
> **Hostname rename listesi (6 host):**
> - PRD-Y-KUBM-01/02 (UPPERCASE → lowercase)
> - PRD-Y-KUBW-02/03/04 (UPPERCASE → lowercase)
> - prd-y-kwrk-05 → prd-y-kubw-05 (kwrk → kubw)

---

## 2. SeaweedFS Cluster (yeni, KURULACAK)

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | SSH root (post-bootstrap) | SSH thor (post-bootstrap) |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|---------------------------|---------------------------|
| PRD-Y-SWFS-01 | prd-y-swfs-01 | 10.51.165.184 | 8 | 8 GB | 48G xfs LVM | 100G ext4 LVM | Rocky 9.7 | 5.14.0-611.49.1 | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-SWFS-02 | prd-y-swfs-02 | 10.51.165.185 | 8 | 8 GB | 48G xfs LVM | 100G ext4 LVM | Rocky 9.7 | 5.14.0-611.49.1 | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-SWFS-03 | prd-y-swfs-03 | 10.51.165.186 | 8 | 8 GB | 48G xfs LVM | 100G ext4 LVM | Rocky 9.7 | 5.14.0-611.49.1 | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

> Şifreler `vm-bootstrap.yml` çalıştırıldıktan sonra geçerli olur. Mevcut geçici root pwd: `Prd@12Odc2026rAssa!!` (vm-bootstrap ile değiştirilecek).
> **Servis:** SeaweedFS dağıtık (replication=001) — master+volume+filer+s3 her node'da. Ports: 9333/8080/8888/8333.

---

## 3. API Gateway (yeni, KURULACAK)

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | OS | Kernel | SSH root (post-bootstrap) | SSH thor (post-bootstrap) |
|----|-------------|-----|------|-----|---------|-----|--------|---------------------------|---------------------------|
| PRD-Y-APGW-01 | prd-y-apgw-01 | 10.135.9.50 | 4 | 4 GB | 96G ext4 LVM | Rocky 9.7 | 5.14.0-611.49.1 | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-Y-APGW-02 | prd-y-apgw-02 | 10.135.9.51 | 4 | 4 GB | 96G ext4 LVM | Rocky 9.7 | 5.14.0-611.49.1 | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

> Şifreler `vm-bootstrap.yml` sonrası. Geçici root pwd: `Prd@12Odc2026rAssa!!`.
> Public LB üstte (`45.145.21.168`) → APGW arası keepalived **kapalı**.

---

## 4. CDP Spark Cluster (mevcut, DOKUNULMAYACAK)

| VM | IP | vCPU | RAM | Disk | OS | SSH | Not |
|----|-----|------|------|------|----|----|-----|
| PRD-Y-SPRK-01 | 10.51.165.205 | 16 | 64 GB | 50+100G | Rocky 9.7 | thor + ed25519 (`thor_prod_spark_ed25519`) | Master+Worker |
| PRD-Y-SPRK-02 | 10.51.165.206 | 16 | 64 GB | 50+100G | Rocky 9.7 | thor + ed25519 | Worker |
| PRD-Y-SPRK-03 | 10.51.165.207 | 16 | 64 GB | 50+100G | Rocky 9.7 | thor + ed25519 | Worker |

> Hardened, root SSH + password disabled cluster-wide. Detay: `PROD-ACCESS-v1.0.md` (üst seviye doc) §CDP Spark.

---

## 4.5 Data Layer + Auxiliary VMs (Bulutistan-managed — **exporter side-car only**)

> ⚠️ **Scope kuralı:** Bu 17 VM'de **`playbooks/{sql,nosql,mq,storage}.yml`** ASLA koşulmaz. Service install/configure Bulutistan tarafından yapılmış, smp-ansible sadece **side-car exporter deploy** (`playbooks/exporters.yml --tags <exporter>`) için bu host'lara dokunabilir.
>
> Bu VM'ler 2026-05-12'de `Bulutistan_Srv.doc`'tan envanteriye eklendi. Hepsi `Prd@12Odc2026rAssa!!` Bulutistan bootstrap root pwd kullanıyor (rotated DEĞİL).
>
> SSH: `root@<ip>` + password (thor user provisioned DEĞİL). Vault: `smp/infrastructure/vm_root/<hostname>` her biri için.

### 4.5.1 PostgreSQL Patroni cluster

| Inventory hostname | Bulutistan VM | IP | Patroni rol (2026-05-12) | Root pwd | Vault |
|--------------------|---------------|-----|--------------------------|----------|-------|
| prd-y-psql-01 | LSAPP-BLTPGR-01 | 10.51.165.177 | replica | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-psql-01` |
| prd-y-psql-02 | LSAPP-BLTPGR-02 | 10.51.165.178 | **primary** | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-psql-02` |
| prd-y-psql-03 | LSAPP-BLTPGR-03 | 10.51.165.179 | replica | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-psql-03` |

Cluster name `prod`. PostgreSQL 14.13 Percona Distribution. Patroni 4.0.1. Exporters: `postgres_exporter` :9110 (Bulutistan-deployed, K8s Prometheus scrape ediyor), Patroni REST :8008.

### 4.5.2 MongoDB ReplicaSet

| Inventory hostname | Bulutistan VM | IP | Mongo rol | Root pwd | Vault |
|--------------------|---------------|-----|-----------|----------|-------|
| prd-y-mong-01 | LSAPP-BLTMNG-01 | 10.51.165.122 | PRIMARY | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-mong-01` |
| prd-y-mong-02 | LSAPP-BLTMNG-02 | 10.51.165.123 | SECONDARY | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-mong-02` |
| prd-y-mong-03 | LSAPP-BLTMNG-03 | 10.51.165.124 | SECONDARY | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-mong-03` |

ReplicaSet `prod`, SCRAM-SHA-1. MongoDB 8.0.x (precise version `db.version()` ile probe). Exporters: `mongodb_exporter` :9216 (drop-in override 2026-05-12 ile `--collector.*` flag'leri etkin, 5131 metric series Prometheus'ta).

### 4.5.3 Redis Sentinel cluster

| Inventory hostname | Bulutistan VM | IP | Redis rol | Root pwd | Vault |
|--------------------|---------------|-----|-----------|----------|-------|
| prd-y-rdis-01 | LSAPP-BLTRED-01 | 10.51.165.174 | slave + sentinel | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-rdis-01` |
| prd-y-rdis-02 | LSAPP-BLTRED-02 | 10.51.165.175 | slave + sentinel | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-rdis-02` |
| prd-y-rdis-03 | LSAPP-BLTRED-03 | 10.51.165.176 | **master** + sentinel | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-rdis-03` |

Sentinel master=mymaster, no TLS. Redis 8.6.1 (custom Bulutistan build, vectorset module). Exporters: `redis_exporter` v1.82.0 :9121 (2026-05-12 paramiko side-car install).

### 4.5.4 RabbitMQ cluster

| Inventory hostname | Bulutistan VM | IP | Root pwd | Vault |
|--------------------|---------------|-----|----------|-------|
| prd-y-rbmq-01 | LSAPP-BLTRAB-01 | 10.51.165.202 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-rbmq-01` |
| prd-y-rbmq-02 | LSAPP-BLTRAB-02 | 10.51.165.203 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-rbmq-02` |
| prd-y-rbmq-03 | LSAPP-BLTRAB-03 | 10.51.165.204 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-rbmq-03` |

RMQ 4.2.4 + Erlang 27.3.4.6. vhost `smartmessage`. Exporters: built-in `rabbitmq_prometheus` plugin :15692 (324 metric Prometheus'ta).

### 4.5.5 etcd (Patroni DCS)

| Inventory hostname | Bulutistan VM | IP | Root pwd | Vault |
|--------------------|---------------|-----|----------|-------|
| prd-y-etcd-01 | LSAPP-BLTETC-01 | 10.51.165.155 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-etcd-01` |
| prd-y-etcd-02 | LSAPP-BLTETC-02 | 10.51.165.156 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-etcd-02` |
| prd-y-etcd-03 | LSAPP-BLTETC-03 | 10.51.165.157 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-etcd-03` |

etcd 3.5.16 (Patroni cluster DCS). `--listen-metrics-urls` localhost-only default — metric scrape şu an YOK (etcd kendi metric'leri opsiyonel, Patroni cluster state metric'leri zaten `patroni-external` job'undan geliyor).

### 4.5.6 HAProxy LB (PG + RMQ proxy)

| Inventory hostname | Bulutistan VM | IP | Root pwd | Vault |
|--------------------|---------------|-----|----------|-------|
| prd-y-hapr-01 | LSPRD-BLTHPR-01 | 10.51.165.71 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-hapr-01` |
| prd-y-hapr-02 | LSPRD-BLTHPR-02 | 10.51.165.72 | `Prd@12Odc2026rAssa!!` | `smp/infrastructure/vm_root/prd-y-hapr-02` |

HAProxy 2.8.14. Listen: 5002 (PG primary), 5003 (PG replica), 5671/5672 (RMQ SSL/NoSSL), 15671/15672 (RMQ Mgmt), 7000 + 8989 (stats). Bu **eski Bulutistan VM LB**'sidir; K8s ingress içindeki `haproxy.smp-ingress` ile karıştırılmamalı. Prometheus scrape şu an YOK (frontend `prometheus` block eklenirse açılabilir, ayrı task).

---

## 5. Mevcut Ön-Durum (2026-05-01 audit, yeni 5 VM)

Tüm 5 yeni VM'de ortak:
- **OS:** Rocky 9.7, kernel `5.14.0-611.49.1.el9_7.x86_64`
- **Pending updates:** 0 (güncel)
- **Reboot needed:** Hayır
- **SELinux:** Enforcing (CLAUDE.md "Permissive" diyor — `common` role düzeltir)
- **Firewalld:** **inactive** ⚠ → `common` enable eder
- **NTP synced:** **No** ⚠ → `common` chrony konfigüre eder
- **SSH harden:** **Yapılmamış** (`PermitRootLogin yes`) → `vm-bootstrap` kapatır
- **`thor` user:** Mevcut (uid 1000) ama key push edilmemiş — `vm-bootstrap` deploy eder
- **swap:** Aktif (8G apgw / 16G swfs) — common K8s VM'lerde kapatır, SWFS/APGW'de bırakır

SWFS-only:
- **`/mnt/data` 100G ext4** mounted ✓
- **`seckin.ataoglu@smartmessage.com`** AD/LDAP user kalıntısı 3 SWFS'de de var → `vm-bootstrap` cleanup'a eklenecek

APGW-only:
- **/mnt/data yok** — CDN cache `/var/cache/nginx` kök diskinde olur (90G boş, yeterli)
- **DMZ subnet'te internal DNS yok** → public resolver kullanılıyor

---

## 6. vm-bootstrap Çalıştırma Komutu (5 VM)

İlk koşum (geçici root pwd ile):
```bash
ansible-playbook -i customers/prod/data.yml \
  -i customers/prod/apigateway.yml \
  playbooks/vm-bootstrap.yml \
  -e ansible_user=root \
  -e 'ansible_password=Prd@12Odc2026rAssa!!' \
  --vault-password-file=~/.config/ansible/prod-vault-pass \
  --forks=5 \
  --limit 'seaweedfs:apigateway'
```

Sonraki koşumlar (thor key + per-host vault pwd):
```bash
ansible-playbook -i customers/prod/data.yml \
  -i customers/prod/apigateway.yml \
  playbooks/vm-bootstrap.yml \
  --vault-password-file=~/.config/ansible/prod-vault-pass
```

---

## 7. Change Log

| Tarih | Değişiklik |
|-------|------------|
| 2026-05-01 | v1.0 — İlk sürüm. 5 yeni VM (2 APGW + 3 SWFS) envanteri. K8s 6 VM cred bekleniyor. 3. master eklenecek. |
| 2026-05-01 | v1.1 — 13 VM tam liste, 8 K8s + 3 SWFS + 2 APGW; Bulutistan tüm root pwd reset → `Prd@12Odc2026rAssa!!`; per-host vault.yml encrypted. |
| 2026-05-01 | v1.2 — kubw-04 cluster'dan çıkarıldı (disk layout farklı). Yarın Bulutistan reprovision standart layout (48G xfs root + 16G swap + 100G ext4 /mnt/data). 4 worker disk de yarın grow olacak (ES 128GB PVC için). PROD bookmarks doc + html bookmark export eklendi (`PROD-BOOKMARKS-v1.0.md` + `prod-bookmarks.html`). |
| 2026-05-02 | v1.3 — PROD LIVE. 7 K8s node Ready (kubw-04 yarın), tüm critical service'ler Running (smp-api 13/13, smp-router 2/2, smp-ui 1/1, smp-observability 23/23 ES GREEN, KEDA 5/5, Vault HA 5/5). Public api/app 302/200. ES storage geçici 30Gi (worker disk grow sonrası 120Gi+). |
| 2026-05-02 | v1.4 — **kubw-04 reprovisioned + cluster join + worker disk grow** ✅. Bulutistan kubw-04'ü 500GB /mnt/data ile yeniden kurdu (47G xfs root + 2G swap + 500G ext4 sdb), Tier 0 vm-bootstrap + Tier 1 RKE2 worker join çalıştırıldı. Diğer 4 worker disk online genişletildi (sda 166G→582G, /mnt/data 100G→491G — Bulutistan auto growpart+pvresize+lvextend+resize2fs). 8/8 K8s Ready, 5/5 Longhorn nodes (capacity ~2.4TB free / 2.5TB total). ES PVC 30Gi → 120Gi (3-node × 120Gi GREEN, 76 shards). Longhorn over-provisioning 100% default + replica-auto-balance best-effort. host_vars şifreleri değişmedi, Vault HA `smp/infrastructure/vm_root/prd-y-kubw-04` ile sync. |
