# SmartMessage Data Layer - Ansible Automation

**Tarih:** 2026-03-31
**Repo:** devops-team/sm.ansible
**Branch:** main

---

## Ne Kuruyoruz?

SmartMessage platformunun tum data layer servislerini tek bir Ansible playbook ile kurup yonetiyoruz. Tek node'dan 3-node HA cluster'a kadar ayni kod tabanini kullaniyoruz.

### Servisler

| Servis | Versiyon | Tek Node | HA/Cluster | Port |
|--------|----------|:--------:|:----------:|------|
| PostgreSQL | 17 | Standalone | Patroni HA (3-node, etcd DCS) | 5432 |
| Oracle | 23ai Free (23.7.0) | Standalone | - | 1521 |
| MSSQL | 2022 (CU24) | Standalone | - | 1433 |
| RabbitMQ | 4.2 (Erlang 27) | Standalone | 3-node cluster (autoheal) | 5672, 5671 (TLS), 15672 (mgmt) |
| Redis | 8.0.6 (source build) | Standalone | Master + 2 Slave + 3 Sentinel | 6379, 26379 (sentinel) |
| MongoDB | 8.0 | Auth + keyFile | 3-node ReplicaSet (priority-based) | 27017 |
| Dragonfly | Latest | Single node | Single node | 6400 |
| SeaweedFS | Latest | master+volume+filer+s3 | Distributed (3 volume node) | 9333, 8080, 8888, 8333 |

---

## Ansible Proje Yapisi

```
sm.ansible/
├── ansible.cfg                    # SSH, caching, callback ayarlari
├── requirements.yml               # Galaxy collections (posix, crypto, mongodb...)
│
├── playbooks/
│   ├── data-layer.yml             # Ana deployment playbook (4 fazli, 8 servis)
│   ├── preflight.yml              # Ortam dogrulama (SSH, disk, DNS, CPU)
│   ├── certificates.yml           # Sadece sertifika dagitimi
│   └── exporters.yml              # Sadece Prometheus exporter kurulumu
│
├── roles/
│   ├── common/                    # OS hazirlik: sysctl, ulimit, THP, firewall
│   ├── certificates/              # TLS sertifika dagitimi (sandbox/prod mapping)
│   ├── postgresql/                # PostgreSQL 17 + Patroni HA (etcd DCS)
│   ├── oracle/                    # Oracle 23ai Free (EL9, expect-based configure)
│   ├── mssql/                     # MSSQL 2022 on Linux (Rocky 9)
│   ├── mongodb/                   # MongoDB 8.0 + ReplicaSet
│   ├── rabbitmq/                  # RabbitMQ 4.2 + Cluster (21 plugin)
│   ├── redis/                     # Redis 8.0 + Sentinel
│   ├── dragonfly/                 # Dragonfly (Redis-uyumlu cache)
│   ├── seaweedfs/                 # SeaweedFS (dagitik object storage)
│   ├── node-exporter/             # Prometheus system metrics
│   ├── postgres-exporter/         # PostgreSQL metrics
│   ├── mongodb-exporter/          # MongoDB metrics (Percona)
│   ├── redis-exporter/            # Redis/Dragonfly metrics
│   └── rabbitmq-exporter/         # RabbitMQ Prometheus plugin
│
├── inventory/
│   ├── dev/hosts.yml              # Dev (basic, tek node)
│   ├── uat/hosts.yml              # UAT (advanced, HA cluster)
│   ├── prod/hosts.yml             # Prod (advanced, HA cluster)
│   ├── test-basic-02/hosts.yml    # Test tek node (anstst-02)
│   └── test-advanced/hosts.yml    # Test 3-node cluster (anstst-02/03/04)
│
├── group_vars/
│   ├── all.yml                    # Global defaults (versiyonlar, TLS, tuning)
│   ├── basic.yml                  # Tek node ayarlari (HA kapali)
│   └── advanced.yml               # Cluster ayarlari (HA acik, replikasyon)
│
├── certs/                         # Hazir TLS sertifikalari (10 yil, RSA 2048)
│   ├── ca.crt / ca.key            # SmartMessage Internal CA (RSA 4096)
│   └── {servis}.{sandbox|prod}.smp.{crt|key|pem|pfx}
│
└── scripts/                       # Yardimci scriptler
```

---

## Calisma Mantigi

### Deployment Modlari

Inventory'deki `deployment_mode` degiskeni her seyi belirliyor:

| Mod | Ne Yapar | Nerede |
|-----|----------|--------|
| `basic` | Tek node, HA kapali, dusuk kaynak | Dev, Test |
| `advanced` | Multi-node, HA/cluster acik, yuksek kaynak | UAT, Prod |

### Playbook Fazlari (data-layer.yml)

```
Faz 1: OS Hazirlik (common role)
  → Tum host'lara: sysctl tuning, ulimit, THP disable, firewall, DNS

Faz 2: TLS Sertifika Dagitimi (certificates role)
  → Servis bazli cert kopyalama: /etc/smartmessage/certs/
  → Ortam mapping: dev/uat/test → sandbox certs, prod → prod certs

Faz 3: Servis Kurulumu (8 servis, tag bazli)
  3a → PostgreSQL (veya Patroni HA)
  3b → MongoDB (veya ReplicaSet)
  3c → RabbitMQ (veya Cluster)
  3d → Redis (veya Sentinel)
  3e → Dragonfly
  3f → SeaweedFS
  3g → Oracle 23ai Free
  3h → MSSQL 2022

Faz 4: Prometheus Exporters
  → node-exporter, postgres-exporter, mongodb-exporter
  → redis-exporter (Redis + Dragonfly), rabbitmq prometheus plugin
```

Her servis rolu otomatik olarak `deployment_mode`'a bakar:
- `basic` → tekil kurulum task'lari
- `advanced` → cluster/HA task'lari (replicaset init, cluster join, sentinel start vs.)

### TLS Yonetimi

```yaml
tls_enabled: true              # Sertifika dagit ve TLS aktif et
tls_nossl_fallback: true       # Hem TLS hem plain port acik (gecis donemi)
# tls_nossl_fallback: false    # Sadece TLS (strict mod, prod icin)
```

Sertifikalar PowerShell ile uretiliyor (`generate-multi-env-tls_v3.ps1`), `certs/` klasorunde duruyor. Her servis icin: `.crt`, `.key`, `.pem`, `.pfx` dosyalari mevcut. Oracle ve MSSQL dahil toplam 10 servis icin sertifika hazir.

---

## Nasil Kullanilir

### Onkosul
```bash
# Galaxy collection'lari kur (ilk seferde)
ansible-galaxy collection install -r requirements.yml
```

### Preflight (ortam kontrolu)
```bash
ansible-playbook -i inventory/dev/hosts.yml playbooks/preflight.yml
```

### Tam Kurulum (tum servisler)
```bash
# Dev (tek node)
ansible-playbook -i inventory/dev/hosts.yml playbooks/data-layer.yml

# UAT (HA cluster)
ansible-playbook -i inventory/uat/hosts.yml playbooks/data-layer.yml

# Prod
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml
```

### Secici Kurulum (tag'ler ile)
```bash
# Sadece RabbitMQ + Redis
ansible-playbook -i inventory/dev/hosts.yml playbooks/data-layer.yml \
  --tags "rabbitmq,redis"

# Sadece veritabanlari
ansible-playbook -i inventory/dev/hosts.yml playbooks/data-layer.yml \
  --tags "postgresql,oracle,mssql"

# Sadece MongoDB
ansible-playbook -i inventory/uat/hosts.yml playbooks/data-layer.yml \
  --tags "mongodb"

# Sadece sertifika dagitimi
ansible-playbook -i inventory/prod/hosts.yml playbooks/certificates.yml

# Sadece exporter'lar
ansible-playbook -i inventory/dev/hosts.yml playbooks/exporters.yml
```

### Mevcut Tag'ler
`common`, `certificates`, `postgresql`, `oracle`, `mssql`, `mongodb`, `rabbitmq`, `redis`, `dragonfly`, `seaweedfs`, `exporters`

---

## Uygulanan Production Tuning

Eski kanitlanmis playbook'lardan alinan pattern'ler:

| Tuning | Servisler | Detay |
|--------|-----------|-------|
| Sysctl kernel tuning | Tumu | tcp_keepalive, backlog, port range, tw_reuse, somaxconn |
| THP disable | Redis, MongoDB | Runtime + systemd boot service |
| Systemd LimitNOFILE | Tumu | Redis/RabbitMQ: 100K, MongoDB: 64K |
| Logrotate | Redis, MongoDB | Haftalik, 12 rotasyon, compress |
| vm.overcommit_memory=1 | Redis | Fork-safe memory |
| vm.swappiness=1 | MongoDB | Swap minimize |

### RabbitMQ Tuning
- max_message_size: 200 MB, consumer_timeout: 30 dk
- vm_memory_high_watermark: 0.7, disk_free_limit: 10 GB
- cluster_partition_handling: autoheal
- 21 plugin aktif (management, prometheus, delayed_message_exchange, shovel, stream, sharding, federation, trust_store, peer_discovery_k8s, tracing...)

### Redis Tuning
- Lazyfree: eviction, expire, server-del, user-del
- maxmemory-policy: allkeys-lru

### MongoDB Tuning
- WiredTiger cache: configurable (default 1GB basic, 4GB advanced)
- Oplog: 2048 MB
- keyFile auth + preferSSL

### Oracle Tuning
- SGA Target: 1GB, PGA Aggregate: 512MB (configurable)
- kernel.shmmax, fs.file-max, fs.aio-max-nr tuned
- Security limits: nproc 16384, nofile 65536, memlock unlimited

---

## Test Sonuclari

### Test Ortami
- **Sunucular:** ANSTST-02/03/04 (10.111.46.141-143), Rocky Linux 9.5/9.7
- **Baglanti:** VPN uzerinden SSH

### Test Matrisi (8 Servis)

| Servis | Basic (Tek Node) | TLS Basic | Advanced (HA) | TLS Advanced |
|--------|:-:|:-:|:-:|:-:|
| PostgreSQL | PASS | PASS | PASS (Patroni 3-node) | PASS |
| Oracle 23ai Free | PASS | - | - | - |
| MSSQL 2022 | PASS | PASS | - | - |
| RabbitMQ | PASS | PASS | PASS | PASS |
| Redis | PASS | PASS | PASS | PASS |
| MongoDB | PASS | PASS | PASS | PASS |
| Dragonfly | PASS | PASS | PASS | PASS |
| SeaweedFS | PASS | PASS | PASS | PASS |

### Dogrulama Detaylari

| Servis | Dogrulama |
|--------|-----------|
| PostgreSQL Patroni | Leader + 2 replica, replication lag: 0, SSL: on |
| Oracle 23ai Free | Instance: OPEN, v23.7.0.25.01, PDB: FREEPDB1 READ WRITE, Listener: 4 service READY |
| MSSQL 2022 | SQL Server 2022 CU24, TLS encrypted connection verified |
| RabbitMQ | Cluster joined, mirrored queues, TLS listeners active |
| Redis Sentinel | Master elected, 2 slaves synced, 3 sentinels quorum |
| MongoDB ReplicaSet | PRIMARY + 2 SECONDARY, oplog synced, SSL: on |

### Kurulum Sureleri

| Senaryo | Node Sayisi | Sure | Not |
|---------|:-----------:|-----:|-----|
| SSL-Free Basic (6 servis) | 1 | ~8 dk | Ilk 6 servis, cert yok |
| SSL-Free Advanced (6 servis) | 3 | ~10 dk | HA cluster, cert yok |
| TLS Basic (6 servis) | 1 | ~22 dk | Tek node + cert copy |
| TLS Advanced (6 servis) | 3 | ~25 dk | HA cluster + cert copy |
| PostgreSQL Patroni HA (TLS) | 3 | ~3:40 | etcd + Patroni + 3 PG node |
| Oracle 23ai Free | 1 | ~15 dk | RPM download + DB creation |
| MSSQL 2022 (TLS) | 1 | ~2:13 | Repo setup + configure |

> VPN uzerinden test edildi (~20ms RTT). Lokal ag'da 3-5x daha hizli olacak.

### SSL Advanced PLAY RECAP
```
anstst-02: ok=207  changed=51  unreachable=0  failed=0  skipped=41
anstst-03: ok=153  changed=34  unreachable=0  failed=0  skipped=58
anstst-04: ok=153  changed=34  unreachable=0  failed=0  skipped=58
```

---

## Ortam Inventory Ornegi

### Basic (Tek Node)
```yaml
all:
  vars:
    env: dev
    deployment_mode: basic
    tls_enabled: true
    tls_nossl_fallback: true
  children:
    postgresql:
      hosts:
        smdev-data-01:
          ansible_host: 10.x.x.x
    oracle:
      hosts:
        smdev-data-01:
          ansible_host: 10.x.x.x
    mssql:
      hosts:
        smdev-data-01:
          ansible_host: 10.x.x.x
    # ... ayni node tum servisler
```

### Advanced (HA Cluster)
```yaml
all:
  vars:
    env: uat
    deployment_mode: advanced
    postgresql_ha_enabled: true
    mongodb_replicaset_enabled: true
    rabbitmq_cluster_enabled: true
    redis_sentinel_enabled: true
  children:
    postgresql:
      hosts:
        pgdb-01: { ansible_host: 10.x.x.1, patroni_role: primary }
        pgdb-02: { ansible_host: 10.x.x.2, patroni_role: replica }
        pgdb-03: { ansible_host: 10.x.x.3, patroni_role: replica }
    mongodb:
      hosts:
        mgdb-01: { ansible_host: 10.x.x.4, mongodb_replicaset_priority: 10 }
        mgdb-02: { ansible_host: 10.x.x.5, mongodb_replicaset_priority: 5 }
        mgdb-03: { ansible_host: 10.x.x.6, mongodb_replicaset_priority: 5 }
    # ...
```

---

## Sonraki Adimlar

- [ ] Strict TLS modu testi (tls_nossl_fallback: false)
- [ ] Oracle TLS (wallet) testi
- [ ] Vault entegrasyonu (sertifika yonetimi)
- [ ] Prometheus exporter dogrulama
- [ ] Production inventory hazirligi
- [ ] Sertifika rotasyon otomasyonu
