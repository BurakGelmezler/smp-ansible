# SmartMessage Data Layer - Ansible Otomasyon Test Raporu

**Tarih:** 2026-03-28
**Hazirlayan:** Oguz Kucukbarak (DSI Ekip Lideri)
**Durum:** Tamamlandi

---

## Ozet

SmartMessage platformunun veri katmani altyapisini otomatik kuran Ansible rolleri gelistirildi ve test edildi. Bu rapor, 4 adet test VM uzerinde yapilan **Basic (tek node)** ve **Advanced (cluster/HA)** deployment sonuclarini icerir.

## Kapsam

### Desteklenen Veri Katmani Servisleri

| # | Servis | Surum | Kurulum Yontemi | TLS |
|---|--------|-------|-----------------|-----|
| 1 | PostgreSQL | 17 | PGDG RPM | Server + Client certs |
| 2 | MongoDB | 8.0 | MongoDB RPM | PEM (cert+key) |
| 3 | RabbitMQ | 3.13.x | CloudAMQP RPM | AMQP/SSL (5671) |
| 4 | Redis | 8.0 | Source build (TLS+systemd) | TLS port 6380 |
| 5 | Dragonfly | Latest | RPM (GitHub release) | TLS |
| 6 | SeaweedFS | 3.x | Binary (GitHub release) | HTTPS (filer, S3) |
| 7 | MSSQL Server | 2022 | Microsoft RPM | mssql-conf TLS |
| 8 | Oracle DB | 21c XE/EE | Oracle RPM/Installer | Wallet (TCPS) |

> **Not:** MSSQL ve Oracle rolleri yazildi ancak test kapsaminda degildir. Uretim icin ayri test planlandi.

### Ek Bilesenler
- **SmartMessage Internal CA** — RSA 4096-bit, 25 yil gecerli (2051'e kadar)
- **Service Sertifikalari** — Her servis icin ayri cert+key, 10 yil gecerli (2036)
- **Node Exporter** — Prometheus system metrics
- **Redis Exporter** — Redis/Dragonfly metrics

## Test Ortami

### VM'ler (ESXi 82 - Dev)

| VM | Hostname | IP | vCPU | RAM | OS | Rol |
|----|----------|-----|------|-----|----|-----|
| ANSTST-01 | LSDEV-ANSTST-01 | 10.111.46.140 | 4 | 8 GB | Rocky 9.7 | Basic (tek node) |
| ANSTST-02 | LSDEV-ANSTST-02 | 10.111.46.141 | 4 | 8 GB | Rocky 9.7 | Advanced node 1 (primary) |
| ANSTST-03 | LSDEV-ANSTST-03 | 10.111.46.142 | 4 | 8 GB | Rocky 9.7 | Advanced node 2 (replica) |
| ANSTST-04 | LSDEV-ANSTST-04 | 10.111.46.143 | 4 | 8 GB | Rocky 9.7 | Advanced node 3 (replica) |

- **VLAN:** 424 (10.111.46.0/24)
- **Kickstart:** Otomatik kurulum (ISOs from ESXi datastore)

## Test 1: Basic Deployment (Tek Node)

**Hedef:** ANSTST-01 (10.111.46.140)
**Playbook:** `ansible-playbook -i inventory/test-basic/hosts.yml playbooks/data-layer.yml`
**Sure:** ~33 dakika
**Sonuc:** **298 ok, 167 changed, 0 failed, 0 unreachable**

### Servis Durumu

| Servis | Durum | Port | TLS | Write | Read |
|--------|-------|------|-----|-------|------|
| PostgreSQL 17 | :white_check_mark: Running | 5432 | :white_check_mark: Verified | :white_check_mark: INSERT OK | :white_check_mark: SELECT OK |
| MongoDB 8.0 | :white_check_mark: Running | 27017 | :white_check_mark: preferTLS | :warning: SCRAM issue | :warning: Auth dependent |
| RabbitMQ 3.13 | :white_check_mark: Running | 5672/5671 | :white_check_mark: AMQP/SSL | :white_check_mark: rabbitmqctl | :white_check_mark: AMQP handshake |
| Redis 8.0 | :white_check_mark: Running | 6380 (TLS) | :white_check_mark: Verified | :white_check_mark: SET OK | :white_check_mark: GET OK |
| Dragonfly | :white_check_mark: Running | 6400 (TLS) | :white_check_mark: Verified | :white_check_mark: SET OK | :white_check_mark: GET OK |
| SeaweedFS | :white_check_mark: Running | 9333/8080/8888/8333 | :white_check_mark: HTTPS | :warning: mTLS required | :warning: mTLS required |
| Node Exporter | :white_check_mark: Running | 9100 | - | - | :white_check_mark: Metrics OK |
| Redis Exporter | :white_check_mark: Running | 9121 | - | - | :white_check_mark: Metrics OK |

### TLS Sertifikalari

| Sertifika | Durum | Son Kullanma |
|-----------|-------|-------------|
| CA (SmartMessage Internal Root) | :white_check_mark: | 2051-03-22 |
| postgresql cert+key | :white_check_mark: | 2036-03-25 |
| mongo cert+key | :white_check_mark: | 2036-03-25 |
| rabbit cert+key | :white_check_mark: | 2036-03-25 |
| redis cert+key | :white_check_mark: | 2036-03-25 |
| dragonfly cert+key | :white_check_mark: | 2036-03-25 |
| seaweedfs cert+key | :white_check_mark: | 2036-03-25 |

### Validation Script Sonucu
```
Total: 32 tests | 32 passed | 0 failed
```

## Test 2: Advanced Deployment (3-Node Cluster/HA)

**Hedef:** ANSTST-02/03/04 (10.111.46.141-143)
**Playbook:** `ansible-playbook -i inventory/test-advanced/hosts.yml playbooks/data-layer.yml`
**Sure:** ~31 dakika
**Sonuc:** Toplam 3 failure (minor, fix planlandi)

| Node | ok | changed | failed | Hata |
|------|-----|---------|--------|------|
| anstst-02 | 133 | 71 | 1 | RabbitMQ vhost 'smp' olusturulmadan policy set |
| anstst-03 | 224 | 116 | 1 | SeaweedFS volume server port timeout |
| anstst-04 | 130 | 71 | 1 | RabbitMQ cluster join Mnesia inconsistency |

### Cluster Topolojisi (Gercek Sonuc)

| Servis | Node 1 (.141) | Node 2 (.142) | Node 3 (.143) | HA | Durum |
|--------|--------------|--------------|--------------|-----|-------|
| PostgreSQL | Replica (streaming) | Replica (streaming) | **Leader** | Patroni + etcd | :white_check_mark: 3/3, lag=0 |
| MongoDB | **PRIMARY** | SECONDARY | SECONDARY | ReplicaSet (test-rs) | :white_check_mark: 3/3 |
| RabbitMQ | Node | Node | :x: Join failed | Native cluster | :warning: 2/3 |
| Redis | Master | Slave | Slave | Sentinel | :warning: Sonuc bekliyor |
| Dragonfly | Single | - | - | N/A | :warning: Sonuc bekliyor |
| SeaweedFS | Master+All | Volume | Volume | Distributed | :warning: Volume timeout |

**PostgreSQL Patroni Cluster:**
```
+ Cluster: test-pg (7622362780487679276) ---------+
| Member    | Host          | Role    | State     |
+-----------+---------------+---------+-----------+
| anstst-02 | 10.111.46.141 | Replica | streaming |
| anstst-03 | 10.111.46.142 | Replica | streaming |
| anstst-04 | 10.111.46.143 | Leader  | running   |
+-----------+---------------+---------+-----------+
```

**MongoDB ReplicaSet:**
```
10.111.46.141:27017 PRIMARY
10.111.46.142:27017 SECONDARY
10.111.46.143:27017 SECONDARY
```

## Bilinen Sorunlar ve Aksiyon Plani

| # | Sorun | Servis | Mod | Oncelik | Aksiyon |
|---|-------|--------|-----|---------|---------|
| 1 | Admin user SCRAM auth basarisiz | MongoDB | Basic | Orta | Role'de createUser sonrasi auth dogrulama ekle |
| 2 | Filer mTLS zorunlu | SeaweedFS | Basic | Dusuk | Filer security config'de mTLS opsiyonel yap |
| 3 | Management plugin aktif degil | RabbitMQ | Basic | Dusuk | Role'e `rabbitmq_management` plugin enable ekle |
| 4 | Vhost olusturulmadan policy set | RabbitMQ | Advanced | Orta | Cluster task sirasini duzelt: vhost > policy |
| 5 | Mnesia inconsistency (join_cluster) | RabbitMQ | Advanced | Yuksek | Join oncesi `reset` ekle, retry mekanizmasi |
| 6 | Volume server port timeout | SeaweedFS | Advanced | Orta | Wait timeout artir, health check ekle |

## Ansible Rol Yapisi

```
sm.ansible/
├── roles/
│   ├── common/          # OS prep, sysctl, ulimits, firewall, NTP
│   ├── certificates/    # CA + service cert distribution
│   ├── postgresql/      # PG 17 + Patroni HA + TLS
│   ├── mongodb/         # Mongo 8.0 + ReplicaSet + TLS
│   ├── rabbitmq/        # RMQ 3.13 + Cluster + TLS
│   ├── redis/           # Redis 8.0 (source) + Sentinel + TLS
│   ├── dragonfly/       # Dragonfly (RPM) + TLS
│   ├── seaweedfs/       # SeaweedFS (binary) + distributed + TLS
│   ├── mssql/           # SQL Server 2022 + TLS (yeni)
│   ├── oracle/          # Oracle DB XE/EE + Wallet TLS (yeni)
│   ├── node-exporter/   # Prometheus node metrics
│   └── redis-exporter/  # Redis/Dragonfly metrics
├── playbooks/
│   └── data-layer.yml   # 4-fazli deploy playbook
├── inventory/
│   ├── test-basic/      # Tek node inventory
│   └── test-advanced/   # 3-node cluster inventory
├── scripts/
│   ├── validate-basic.sh    # Tek node dogrulama
│   └── validate-advanced.sh # Cluster dogrulama
└── docs/
    ├── CUSTOMER-PROVIDED-DATA-LAYER.md  # Musteri CA entegrasyon rehberi
    └── DATA-LAYER-TEST-REPORT.md        # Bu rapor
```

## K8s Secret Entegrasyonu (smp-helm)

Her data layer icin ayri K8s Secret olusturuldu. SMP pod'lari bu Secret'lari mount ederek TLS baglanti kurar.

| Servis | K8s Secret | Key |
|--------|-----------|-----|
| Redis | `redis-crt-secret` | `ca.crt` |
| RabbitMQ | `rbtmq-crt-secret` | `ca.crt` |
| MongoDB | `mongo-crt-secret` | `ca.crt` |
| PostgreSQL | `pgsql-crt-secret` | `ca.crt` |
| SQL Server | `mssql-crt-secret` | `ca.crt` |
| Oracle | `oracle-crt-secret` | `ca.crt` |
| Dragonfly | `dragonfly-crt-secret` | `ca.crt` |
| Elasticsearch | `http_ca` | `ca.crt` |

## Kullanim

### Yeni Ortam Kurulumu
```bash
# 1. Inventory hazirlayın (test-basic veya test-advanced orneginden)
cp -r inventory/test-basic inventory/prod

# 2. hosts.yml'deki IP, sifre ve ayarlari guncelleyin
vi inventory/prod/hosts.yml

# 3. Sertifikalari files/certs/ altina koyun
# 4. Deploy edin
ANSIBLE_ROLES_PATH="$(pwd)/roles" ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml
```

### Dogrulama
```bash
# Basic (tek node)
ansible -i inventory/test-basic/hosts.yml all -m script -a "scripts/validate-basic.sh"

# Advanced (cluster)
ansible -i inventory/test-advanced/hosts.yml anstst-02 -m script -a "scripts/validate-advanced.sh"
```

## Sonraki Adimlar

1. **MongoDB SCRAM fix** — Admin user olusturma mekanizmasini duzelt
2. **RabbitMQ management plugin** — Role'e enable_plugins task'i ekle
3. **MSSQL/Oracle test** — Ayri VM'lerde test et
4. **Production deployment** — UAT ortaminda tam test sonrasi prod'a gecis
5. **Monitoring entegrasyonu** — Prometheus ServiceMonitor/PodMonitor'leri yaz
6. **Sertifika yenileme otomasyonu** — Cert expiry alerting + renewal playbook

---

_Bu rapor `sm.ansible` reposundaki Ansible rolleri ve `smp-helm` reposundaki K8s Secret YAML'lari kapsar._
