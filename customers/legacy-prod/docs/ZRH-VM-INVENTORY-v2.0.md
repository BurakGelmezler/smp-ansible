# ZRH VM Inventory

**Version:** 2.0 | **Tarih:** 2026-04-22 | **Ortam:** PROD | **Customer:** Zurich | **DC:** Bulutistan (Y)

> **Hand-maintained** — `customer-docs` role tarafından YAZILMAZ (bkz. `customers/legacy-prod/group_vars/all/main.yml` override).
> **Uygulama/servis credential'ları** için `ZRH-ACCESS-v2.0.md` dosyasına bakınız.
> **Ticari koşullar, fiyat/tahsis, SLA, kapasite dağıtımı** için `ZRH-COMMERCIAL-v1.0.md` dosyasına bakınız.
> Bu dosya sadece **VM envanteri + OS-level erişim** içindir.
>
> **Live spec audit (2026-04-29):** Tablolar **prod ile hizalı** — VM-başına `dmidecode -t memory` + `nproc` doğrulamasıyla. Toplam: **298 vCPU / 988 GB RAM / ~9.560 GB disk** (sözleşme tahsisi: 304 / 1.012 / 12.987). Detay: `ZRH-COMMERCIAL-v1.0.md` §7. **1 VM slot rezerv** olarak `zrh-y-sprk-01` provisioned (22 vCPU / 64 GB / +300 GB data — orijinal plan 8/64'tü, Bulutistan daha cömert verdi); detay §3.1.

---

## Adlandırma Standardı

- **VM Name (vCenter):** `ZRH-Y-{ROL}-{NUMARA}` (UPPERCASE)
- **OS Hostname:** `zrh-y-{rol}-{numara}` (lowercase)
- **Suffix `-Y`:** Bulutistan DC (vs `-X` = Doruk Net)
- **`<ROL>`** = 4 karakter (APGW, KUBM, KUBW, PSQL, MONG, RDIS, RBMQ, ETCD, SWFS)

---

> **Vault mirror (Stage 3 part 2, 2026-05-01):** Tüm 25 VM'in root + thor password'leri `smp/infrastructure/vm_root/<hostname>` path'lerinde Vault'ta da var (operator referans + ileride rotation).

## Network

| Zone | CIDR | Açıklama |
|------|------|----------|
| DMZ | `10.12.9.0/24` | Nginx API Gateway (dışa açık, keepalived VIP `10.12.9.50`) |
| PROD | `192.168.74.0/24` | İç sunucular (K8s, data layer, SeaweedFS) |
| K8s Pod | `10.42.0.0/16` | Cilium (RKE2'de canal skip, Cilium helm deploy) |
| K8s Service | `10.43.0.0/16` | ClusterIP range |
| K8s VIP | `192.168.74.50` | kube-vip (control plane HA, `ens33`) |

**DNS:** 1.1.1.1 (Cloudflare) + 8.8.8.8 (Google).
**VPN:** SSL VPN gerekli (customer provides).

---

## 1. K8s Cluster Node'ları

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Role | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|------|----------|----------|
| ZRH-Y-KUBM-01 | zrh-y-kubm-01 | 192.168.74.40 | 8  | 24 GB  | 32G | 81G   | Rocky 9.7 | 5.14.0-611.47.1 | master,etcd | `E1JlGnxZVHERHSBV4p` | `gbTbxTX5A8cX3Z2Z9Y` |
| ZRH-Y-KUBM-02 | zrh-y-kubm-02 | 192.168.74.16 | 8  | 24 GB  | 37G | 97G   | Rocky 9.7 | 5.14.0-611.47.1 | master,etcd | `OVAzvf8N9L1esVzOMd` | `IFzo4jbwHMTchobxDZ` |
| ZRH-Y-KUBM-03 | zrh-y-kubm-03 | 192.168.74.41 | 8  | 24 GB  | 37G | 97G   | Rocky 9.7 | 5.14.0-611.47.1 | master,etcd | `K7fb7153a1285c4`    | `Tcf4b81977f1479`    |
| ZRH-Y-KUBW-01 | zrh-y-kubw-01 | 192.168.74.17 | 32 | 112 GB | 37G | 1000G | Rocky 9.7 | 5.14.0-611.47.1 | worker | `lv80WzOEZpfJdCbOz0` | `5zGZ5L6OwSej2tvj7m` |
| ZRH-Y-KUBW-02 | zrh-y-kubw-02 | 192.168.74.18 | 32 | 112 GB | 37G | 1000G | Rocky 9.7 | 5.14.0-611.47.1 | worker | `i60iffAAX4t58UXCgH` | `Dt0TKHrZl1biq4SuLv` |
| ZRH-Y-KUBW-03 | zrh-y-kubw-03 | 192.168.74.19 | 32 | 112 GB | 37G | 1000G | Rocky 9.7 | 5.14.0-611.47.1 | worker | `eZSS8PNfTt2YeAJkNK` | `VCkElBTxn48e0QKhhi` |

**Control Plane VIP:** `192.168.74.50` (kube-vip, `ens33`)
**RKE2 data-dir:** `/mnt/data/rancher/rke2` (OS disk 37G yetersiz, data ayrı mount)

---

## 2. Data Layer VM'leri

### 2.1 SQL Databases (PostgreSQL HA — Patroni)

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Servis / Rol | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|--------------|----------|----------|
| ZRH-Y-PSQL-01 | zrh-y-psql-01 | 192.168.74.20 | 16 | 64 GB | 37G | 983G | Rocky 9.7 | 5.14.0-611.47.1 | PostgreSQL 18 (:5432, Patroni replica) | `f8WLlBuaHJVCweNSmT` | `2Oq9FsxPLnv0idMfws` |
| ZRH-Y-PSQL-02 | zrh-y-psql-02 | 192.168.74.21 | 16 | 64 GB | 37G | 983G | Rocky 9.7 | 5.14.0-611.47.1 | PostgreSQL 18 (:5432, Patroni leader) | `t3f7sw4OadKcoAS0Ee` | `M0bpI7A01KJrgrRGLZ` |
| ZRH-Y-PSQL-03 | zrh-y-psql-03 | 192.168.74.22 | 16 | 64 GB | 37G | 983G | Rocky 9.7 | 5.14.0-611.47.1 | PostgreSQL 18 (:5432, Patroni replica) | `1WwtYZJnQ8eVxLEEJk` | `LU2vphV6JYYTta0v9t` |
| ZRH-Y-ETCD-01 | zrh-y-etcd-01 | 192.168.74.32 | 2  | 4 GB  | 37G | 97G  | Rocky 9.7 | 5.14.0-611.47.1 | etcd (Patroni DCS, :2379 :2380) | `GWlhhXYvMkGywgjYyN` | `7L6VDzlRAobOSBGbwf` |
| ZRH-Y-ETCD-02 | zrh-y-etcd-02 | 192.168.74.33 | 2  | 4 GB  | 37G | 97G  | Rocky 9.7 | 5.14.0-611.47.1 | etcd (Patroni DCS, :2379 :2380) | `R03H2DELjXvQtGYESD` | `XLcvUK723CleVUcSe0` |
| ZRH-Y-ETCD-03 | zrh-y-etcd-03 | 192.168.74.34 | 2  | 4 GB  | 37G | 97G  | Rocky 9.7 | 5.14.0-611.47.1 | etcd (Patroni DCS, :2379 :2380) | `Uw2t1DO0BK2eCDK83u` | `PGBreE6niwoZ2rBO8T` |

> Patroni leader dinamik — `patronictl list` ile kontrol et. etcd cluster Patroni'nin DCS backend'i — leader seçimi ve cluster config burada.

### 2.2 NoSQL / Document (MongoDB ReplicaSet)

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Servis / Rol | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|--------------|----------|----------|
| ZRH-Y-MONG-01 | zrh-y-mong-01 | 192.168.74.23 | 16 | 48 GB | 37G | 196G | Rocky 9.7 | 5.14.0-611.47.1 | MongoDB 7 (:27017, smp-rs-prod primary) | `awLm7pX38djV27t1YU` | `FAfsbDIaxV94mbmSi1` |
| ZRH-Y-MONG-02 | zrh-y-mong-02 | 192.168.74.24 | 16 | 48 GB | 37G | 196G | Rocky 9.7 | 5.14.0-611.47.1 | MongoDB 7 (:27017, secondary)         | `dhqNMhEbi1RLwUxJ7W` | `YN5NObbvhdMaNuedRO` |
| ZRH-Y-MONG-03 | zrh-y-mong-03 | 192.168.74.25 | 16 | 48 GB | 37G | 196G | Rocky 9.7 | 5.14.0-611.47.1 | MongoDB 7 (:27017, secondary)         | `ODLSZ8B0HOuStgu4D4` | `z8zuQgCAim2wBYPHnO` |

### 2.3 Cache / In-Memory (Redis Sentinel)

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Servis / Rol | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|--------------|----------|----------|
| ZRH-Y-RDIS-01 | zrh-y-rdis-01 | 192.168.74.26 | 8 | 32 GB | 37G | 97G | Rocky 9.7 | 5.14.0-611.47.1 | Redis 8 (:6379 :6380 TLS, master) + Sentinel (:26379 :26380) | `AabcYR49sG7zGvDxtG` | `BfpEdaqSdezCAZ5yOE` |
| ZRH-Y-RDIS-02 | zrh-y-rdis-02 | 192.168.74.27 | 8 | 32 GB | 37G | 97G | Rocky 9.7 | 5.14.0-611.47.1 | Redis 8 (slave) + Sentinel                         | `Gqf8ACTfEkLQbSAOMe` | `6eCV2xuIw4kfXWRhPR` |
| ZRH-Y-RDIS-03 | zrh-y-rdis-03 | 192.168.74.28 | 8 | 32 GB | 37G | 97G | Rocky 9.7 | 5.14.0-611.47.1 | Redis 8 (slave) + Sentinel                         | `1sId9HmPNzBEdhxyTa` | `Zx4DsO5Lln7I6gUBol` |

> Sentinel master name: `smp-redis` (HA failover).

### 2.4 Messaging / Queue (RabbitMQ Cluster)

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Servis / Rol | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|--------------|----------|----------|
| ZRH-Y-RBMQ-01 | zrh-y-rbmq-01 | 192.168.74.29 | 8 | 24 GB | 37G | 196G | Rocky 9.7 | 5.14.0-611.47.1 | RabbitMQ 4.2 (:5672 :5671 TLS :15672 mgmt, disc node) | `vr85jQuZh1cC3bnYCp` | `9Wav2kxEvncM3h5dQ1` |
| ZRH-Y-RBMQ-02 | zrh-y-rbmq-02 | 192.168.74.30 | 8 | 24 GB | 37G | 196G | Rocky 9.7 | 5.14.0-611.47.1 | RabbitMQ 4.2 (disc node)                              | `P8YlZ9HiKT4qRc9xaH` | `a0sSsraAlbEcM3vhH5` |
| ZRH-Y-RBMQ-03 | zrh-y-rbmq-03 | 192.168.74.31 | 8 | 24 GB | 37G | 196G | Rocky 9.7 | 5.14.0-611.47.1 | RabbitMQ 4.2 (disc node)                              | `XltdgZeAfbNDTiKw9f` | `lLrBj66nb48VLVfdvs` |

> Cluster name: `smp-rmq-prod`. vhost: `smp_zurich_prod`. Erlang 27.

### 2.5 Object Storage / File (SeaweedFS)

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Servis / Rol | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|--------------|----------|----------|
| ZRH-Y-SWFS-01 | zrh-y-swfs-01 | 192.168.74.37 | 2 | 8 GB | 37G | 196G | Rocky 9.7 | 5.14.0-611.47.1 | SeaweedFS (Master :9333, Volume :8080, Filer :8888, S3 :8333) — single-node | `JnjNZ24rih5jYPs3Ay` | `4pQ42epKT7PVrVoXKC` |

> S3 endpoint SMP media uploads için kullanılır. Cluster-mode'a çıkarma opsiyonel (workload artarsa volume servers eklenebilir).
>
> **Spec note (2026-04-29 audit):** Live `dmidecode -t memory` + `nproc` → 2 vCPU / 8 GB. VM Apr 17 11:57'de `ZRH-Y-SWD-01` (16 GB) → 8 GB'a düşürüldü; orijinal Apr 10 install 32 GB'tı (gold image — KM/KW/RAB/NFS/SRE/ELK rolleri için yeniden boyutlandırıldı, son ayarı 8 GB). Tek-node SeaweedFS workload'ı şu an %12 RAM / %25 CPU — yetiyor. İlerde object workload artarsa: 8/16'a (resize ticket) ya da 3-node cluster (volume servers eklenebilir).

---

## 3. Altyapı / Gateway VM'leri

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Servis / Rol | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|--------------|----------|----------|
| ZRH-Y-APGW-01 | zrh-y-apgw-01 | 10.12.9.10 | 2 | 8 GB | 37G | 97G | Rocky 9.7 | 5.14.0-611.47.1 | Nginx API Gateway (reverse proxy, TLS) — keepalived **active** | `t6Viw16YZJWCc4y0wP` | `PxxeYUyIyRvh0CI70p` |
| ZRH-Y-APGW-02 | zrh-y-apgw-02 | 10.12.9.11 | 2 | 8 GB | 37G | 97G | Rocky 9.7 | 5.14.0-611.47.1 | Nginx API Gateway — keepalived **passive**                    | `4VRHyoCK5VfA0qNJjb` | `mJziltUlVBNBvm4qBc` |

**VIP:** `10.12.9.50` (keepalived active/passive, `ens33`).
**Public NAT:** customer-side, `<customer-domain>` kayıtları APGW VIP'ine çözülür.

---

## 3.1 Spare / Standby VM

Acil kapasite için provisioned, şu an boş duran rezerv VM. Sözleşme planında "1 VM slot rezerv" olarak yer alıyordu (`ZRH-COMMERCIAL-v1.0.md` §7); aşağıdaki değerler **Bulutistan tarafından gerçek olarak teslim edilen** spec'tir.

| VM | OS Hostname | IP | vCPU | RAM | OS Disk | /mnt/data | OS | Kernel | Servis / Rol | SSH root | SSH thor |
|----|-------------|-----|------|-----|---------|-----------|-----|--------|--------------|----------|----------|
| ZRH-Y-SPRK-01 | zrh-y-sprk-01 | 192.168.74.42 | 22 | 64 GB | 50G | 300G | Rocky 9.7 | 5.14.0-611.5.1 | spare/standby (boş — herhangi bir SMP rolü için hazır) | `Odc123456!` | (yok — `thor` user provisioned değil) |

> **Kullanım:** Acil kapasite (ek worker, geçici migration target, yeni servis prototipi). Devreye alındığında: hostname yeniden adlandır → `customers/legacy-prod/data.yml` veya `k8s.yml` inventory'sine ekle → ilgili playbook çalıştır → ZRH-COMMERCIAL §7 capacity hesabını güncelle. Yeni rolüne girince bu §3.1'den çıkarılır, ilgili §2.x altına taşınır. **Provisioning zamanı:** 2026-04-29 (Bulutistan).
>
> **Plan vs gerçek:** §10 changelog'da rezerv slot "8 vCPU / 64 GB" olarak planlanmıştı; Bulutistan **22 vCPU / 64 GB** ile teslim etti (3× CPU + aynı RAM). Sözleşme tahsisi içinde — `ZRH-COMMERCIAL-v1.0.md §2.1` toplam VM kapasite hesabını güncelle.

---

## 4. K8s-İçi Servisler (VM Değil)

Aşağıdakiler ayrı VM olarak deploy edilmez; K8s cluster içinde pod olarak çalışır. Operasyonel detaylar için `ZRH-ACCESS-v2.0.md §7` (Vault) ve ilgili §6 alt-tabloları.

| Servis | Namespace | Erişim | Chart |
|--------|-----------|--------|-------|
| HashiCorp Vault (HA Raft, 3 pod) | `smp-secret` | `http://192.168.74.50:30820` (NodePort) | `smp-helm/smp-secret` |
| Longhorn (distributed block storage, 3 replica) | `longhorn-system` | UI `http://192.168.74.50:32088` | `smp-helm/longhorn-system` |
| Rancher (cluster management UI) | `cattle-system` | `https://192.168.74.50:31443` | `smp-helm/rancher-chart` |
| ArgoCD (GitOps) | `smp-delivery` | `http://192.168.74.50:31180` | `argo/argo-cd` 9.4.16 (app v3.3.5) |
| HAProxy (data-layer LB: PG + RMQ) | `smp-ingress` | Stats `http://192.168.74.50:30989/stats` | `smp-helm/smp-ingress` |
| SMP API + Worker + UI | `smp-api`, `smp-worker`, `smp-ui` | See `ZRH-ACCESS-v2.0.md §6.1` | `smp-helm/smp-*-chart` |
| Observability (ECK, Prom, Jaeger, OTel, APM) | `smp-observability` | See `ZRH-ACCESS-v2.0.md §6.3` | çok chart |
| SRE workstation (ansible + kubectl + helm + hubble + grpcurl pod) | `smp-sre` | `kubectl -n smp-sre exec -it deploy/sre -- bash` | `smp-helm/smp-sre` |

---

## 4.1 Host-Level Exporters (Prometheus scrape targets)

Host-side exporter'lar sm.ansible roller tarafından yüklenir. In-cluster Prometheus `additionalScrapeConfigs` (smp-helm `customers/legacy-prod/values/kube-prometheus.yaml`) aşağıdaki target'ları scrape eder.

| Rol | Host grubu | Exporter | Port | Ansible role |
|---|---|---|---|---|
| Node (her VM) | tüm 24 VM | node_exporter | 9100 | `node-exporter` |
| Etcd | zrh-y-etcd-01/02/03 | etcd built-in `/metrics` | 2379 | `etcd` |
| PSQL | zrh-y-psql-01/02/03 | postgres_exporter | 9187 | `postgres-exporter` |
| PSQL | zrh-y-psql-01/02/03 | Patroni built-in | 8008 | `postgresql` (Patroni) |
| MongoDB | zrh-y-mong-01/02/03 | mongodb_exporter | 9216 | `mongodb-exporter` |
| Redis | zrh-y-rdis-01/02/03 | redis_exporter | 9121 | `redis-exporter` |
| RabbitMQ | zrh-y-rbmq-01/02/03 | rabbitmq_prometheus plugin | 15692 | `rabbitmq-exporter` |
| Nginx | zrh-y-apgw-01/02 | nginx stub_status + nginx_exporter | 9113 | `nginx` |
| SeaweedFS | zrh-y-swfs-01 | Master `-metricsPort` | 9321 | `seaweedfs` |
| SeaweedFS | zrh-y-swfs-01 | Volume `-metricsPort` | 9322 | `seaweedfs` |
| SeaweedFS | zrh-y-swfs-01 | Filer `-metricsPort` | 9323 | `seaweedfs` |
| SeaweedFS | zrh-y-swfs-01 | S3 `-metricsPort` | 9324 | `seaweedfs` |

Grafana dashboard'ları ConfigMap (`grafana_dashboard=1` label) olarak provision edilir; `smp-observability/values-kube-prometheus-prod.yaml` + kube-prometheus-stack default dashboard'ları + Zurich özel panolar.

---

## 5. thor — SSH Access (ZRH ortak)

Tüm 24 ZRH VM'inde `thor` için NOPASSWD:ALL sudo yetkisi var ve aşağıdaki ed25519 key ile passwordless login yapılabilir.

> **Not:** `root` için SSH login **kapatıldı** (`PermitRootLogin no`). Root parolaları yukarıda listelendi çünkü:
> - Konsol (VMware Web UI / iKVM) üzerinden hâlâ root login çalışır.
> - `thor` ile `sudo su -` yapıldığında root kabuğu açılabilir (parolasız, NOPASSWD:ALL).

- **Oluşturma:** 2026-04-17
- **Algoritma:** ed25519
- **Comment:** `thor@zurich-smp`
- **Local path:** `~/.ssh/zurich_thor` (private) + `~/.ssh/zurich_thor.pub` (public)
- **Permissions:** `chmod 600 ~/.ssh/zurich_thor`
- **Sudo rule:** `/etc/sudoers.d/thor` → `thor ALL=(ALL) NOPASSWD:ALL`
- **Kullanım:** `ssh -i ~/.ssh/zurich_thor thor@<ip>`

### Public Key

```
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBDMnlsisKhO4riCcwBRc1Rp+W+h5Wz8X5tYXnASk0fm thor@zurich-smp
```

### Private Key

```
-----BEGIN OPENSSH PRIVATE KEY-----
b3BlbnNzaC1rZXktdjEAAAAABG5vbmUAAAAEbm9uZQAAAAAAAAABAAAAMwAAAAtzc2gtZW
QyNTUxOQAAACAQzJ5bIrCoTuK4gnMAUXNUaflvoeVs/F+bWF5wEpNH5gAAAJj6QaE8+kGh
PAAAAAtzc2gtZWQyNTUxOQAAACAQzJ5bIrCoTuK4gnMAUXNUaflvoeVs/F+bWF5wEpNH5g
AAAECGryMLEmd2ITe+9lXKgPUWbERHOnTL6zdzgH571p4AYBDMnlsisKhO4riCcwBRc1Rp
+W+h5Wz8X5tYXnASk0fmAAAAD3Rob3JAenVyaWNoLXNtcAECAwQFBg==
-----END OPENSSH PRIVATE KEY-----
```

---

## 6. Ansible Inventory

```
smp-ansible/customers/legacy-prod/
├── data.yml             # Data layer inventory (etcd/psql/mong/rdis/rbmq/swfs)
├── k8s.yml              # RKE2 cluster inventory (kubm/kubw)
├── apigateway.yml       # DMZ Nginx inventory (apgw)
├── host_vars/           # Per-VM root/thor passwords (ansible-vault encrypted)
├── docs/                # Bu doküman + VM-INVENTORY + DELIVERY-REPORT
└── group_vars/
    ├── all/
    │   ├── main.yml     # Non-sensitive (DNS, timezone, TLS, HA flags, PKI endpoint)
    │   └── vault.yml    # ansible-vault encrypted (Vault root token, unseal keys, RKE2 token, service passwords fallback)
    └── nginx.yml        # APGW override (cert_provider=static, VIP)
```

**Ansible-Vault parolası:** `mGJsZdccfP3A3JBC` — `~/.config/ansible/legacy-prod-vault-pass` olarak operator makinesinde tutulur (`chmod 600`).

### Deploy komutları

```bash
# Tüm site (ilk kurulum)
ansible-playbook -i customers/legacy-prod/k8s.yml -i customers/legacy-prod/data.yml -i customers/legacy-prod/apigateway.yml \
  playbooks/site.yml --vault-password-file=~/.config/ansible/legacy-prod-vault-pass

# K8s cluster (RKE2 + Cilium + kube-vip + Longhorn + Rancher)
ansible-playbook -i customers/legacy-prod/k8s.yml playbooks/kubernetes.yml \
  --vault-password-file=~/.config/ansible/legacy-prod-vault-pass

# Data layer (PG Patroni + MongoDB RS + Redis Sentinel + RabbitMQ + SeaweedFS)
ansible-playbook -i customers/legacy-prod/data.yml playbooks/sql.yml \
  --vault-password-file=~/.config/ansible/legacy-prod-vault-pass

# Patroni sadece (ör. WAL retention sonrası config update)
ansible-playbook -i customers/legacy-prod/data.yml playbooks/sql.yml \
  --tags postgresql --limit postgresql \
  --vault-password-file=~/.config/ansible/legacy-prod-vault-pass

# Nginx API Gateway
ansible-playbook -i customers/legacy-prod/apigateway.yml playbooks/apigateway.yml \
  --vault-password-file=~/.config/ansible/legacy-prod-vault-pass

# Vault bootstrap (init + unseal + PKI + AppRole)
ansible-playbook -i customers/legacy-prod/k8s.yml playbooks/vault-bootstrap.yml \
  --vault-password-file=~/.config/ansible/legacy-prod-vault-pass

# Docs yeniden render (delivery report, bookmarks)
ansible-playbook -i customers/legacy-prod/k8s.yml -i customers/legacy-prod/data.yml -i customers/legacy-prod/apigateway.yml \
  playbooks/docs.yml --vault-password-file=~/.config/ansible/legacy-prod-vault-pass
```

---

## 7. Toplam Kaynak

| Metrik | Değer |
|---|---|
| Toplam VM | 25 (24 aktif + 1 spare) |
| — K8s cluster | 6 (3 master + 3 worker) |
| — Data layer | 16 (3 PSQL + 3 ETCD + 3 MONG + 3 RDIS + 3 RBMQ + 1 SWFS) |
| — Altyapı / Gateway | 2 (APGW) |
| — Spare / Standby | 1 (SPRK-01, boş) |
| Toplam vCPU | **298** (aktif 276 + spare 22) |
| Toplam RAM | **988 GB** (aktif 924 + spare 64) |
| Toplam OS Disk | ~890 GB (aktif ~840 + spare 50) |
| Toplam /mnt/data | ~5,0 TB (aktif ~4,7 + spare 300 GB) |
| Kubernetes | RKE2 v1.35.3+rke2r3 |
| OS | Rocky Linux 9.7, kernel 5.14.0-611.47.1.el9_7.x86_64 (SPRK-01: 5.14.0-611.5.1) |

> **Doğrulama:** 2026-04-29 audit'inde 25 VM × `nproc` + `dmidecode -t memory` ile teyit edildi. Sözleşme tahsisi (304 / 1.012 / 12.987) içinde **6 vCPU + 24 GB + ~3,4 TB** boşluk kaldı.

> Kontrat tahsisi, atıl buffer, fatura modeli, SLA ve kaynak dağıtım kararı için bkz. `ZRH-COMMERCIAL-v1.0.md`.


---

## 8. Change Log

| Tarih | Versiyon | Değişiklik |
|-------|----------|------------|
| 2026-04-17 | v1.0 | İlk sürüm. RKE2 cluster up (5/5 Ready), Vault HA init, data layer + observability stack, Rancher |
| 2026-04-19 | v1.1 | KUBM-03 (192.168.74.41) eklendi, 3-node control-plane Ready |
| 2026-04-20 | v1.2 | K8s storage: Longhorn (smp-helm/longhorn-system, 3-replica, default SC). Tüm PVC Longhorn'a |
| 2026-04-21 | v1.3 | Patroni replication incident; `patronictl reinit` ile 3 node streaming'e döndü |
| 2026-04-22 | v2.0 | Dokümanlar Zurich için yeniden yapılandırıldı (DEV pattern'a hizalı). Patroni WAL retention canlıya uygulandı (wal_keep_size 1GB→8GB, max_slot_wal_keep_size 32GB). ArgoCD deploy (`smp-delivery` ns, NodePort 31180/31480). smp-helm customers/legacy-prod/ consolidation. thor SSH key dokümana gömüldü |
| 2026-04-29 | v2.1 | **Live spec audit (25 VM × dmidecode -t memory + nproc).** 23 VM doc'la birebir; **2 drift düzeltildi:** (1) **SWFS-01 spec drift** — doc'taki `8 vCPU / 16 GB` hiçbir zaman aktive olmamış, live `2 vCPU / 8 GB`. Kernel boot log'larından (`/var/log/messages-20260412..20260419`) VM tarihçesi: 10 Apr install 32 GB (gold image — KM/KW/RAB/NFS/SRE/ELK rolleri için bumped 128/32/16 oynadı), 13 Apr 09:42 ZRCH-ELK01 16 GB'a indirildi, 17 Apr 11:57 ZRH-Y-SWD-01 final 8 GB. Doc artık live'a hizalı (§2.5). (2) **§3.1 Spare/Standby VM bölümü eklendi** — `zrh-y-sprk-01` (192.168.74.42, 22 vCPU / 64 GB / 50G+300G, root: `Odc123456!`). Plan 8/64'tü, Bulutistan 22/64 ile teslim etti (3× CPU + aynı RAM). §1 RESIZE PENDING note + §7 Toplam Kaynak tablosu spare dahil yeniden hesaplandı (298 vCPU / 988 GB / ~890 GB OS / ~5,0 TB data). Sözleşme aşımı yok (304 / 1.012 / 12.987 içinde 6 vCPU + 24 GB + ~3,4 TB boşluk) |
