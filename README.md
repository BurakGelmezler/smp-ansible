# SM.Ansible - SmartMessage Infrastructure Automation

SmartMessage platformunun tum altyapi katmanlarini kuran Ansible projesidir:
- **Data Layer**: PostgreSQL, MongoDB, RabbitMQ, Redis, Dragonfly, SeaweedFS, Oracle, MSSQL, IBM MQ, Kafka, Spark, ClickHouse
- **API Gateway**: Nginx reverse proxy (basic + HA/Keepalived)
- **Kubernetes**: RKE2 (CNCF certified K8s)
- **TLS/PKI**: Static sertifika + HashiCorp Vault PKI entegrasyonu
- **Monitoring**: Prometheus exporter'lar (node, PG, Mongo, Redis, RMQ, vs.)

## Deployment Modlari

| Mod | Ortam | Aciklama |
|-----|-------|----------|
| **Basic** | Dev, kucuk deployment | Her servis tek instance (cluster/HA yok). VM sayisi mode ile ilgili degil — servisler ayri veya ortak VM'lerde olabilir. K8s: 1 master + 3 worker. |
| **Advanced** | UAT, Prod, customer prod | Her servis HA cluster (Patroni, ReplicaSet, RMQ Cluster, Sentinel, Keepalived). K8s: 3 master + 3+ worker. |

**Opsiyonel servisler** (Oracle, MSSQL, IBM MQ, Kafka, Spark, ClickHouse): inventory'de ilgili grup tanimliysa kurulur, tanimli degilse atlanir. Musteri/ortam neyi kullaniyorsa o grubu inventory'ye yazar.

## TLS / Sertifika Yonetimi

| Yontem | Degisken | Aciklama |
|--------|----------|----------|
| **Static** | `cert_provider: "static"` | `certs/` dizininden kopyalar |
| **Vault PKI** | `cert_provider: "vault"` | HashiCorp Vault'tan issue eder |
| **Self-signed** | Otomatik fallback | Nginx: ne static ne vault varsa self-signed uretir |

Mevcut wildcard sertifikalar (GoDaddy):
- `certs/wildcard.aka.sm.*` — Dev/UAT/Test ortamlari
- `certs/wildcard.smartmessage.com.*` — Production
- `certs/godaddy-intermediate.crt` — GoDaddy Intermediate CA

## Kurulum dokümanları

**İki kurulum modu, AYNI yapı** (tier sırası birebir aynı; tek fark artifact kaynağı).
Tüm kurulum rehberleri **platform-artifacts (delivery repo)** altında toplanmıştır:

| Mod | Doküman |
|-----|---------|
| 🌐 **Online (GHCR)** | [platform-artifacts `docs/KURULUM-ONLINE.md`](https://github.com/smartmessage/platform-artifacts/blob/main/docs/KURULUM-ONLINE.md) |
| 📦 **Offline (Air-Gap)** | [platform-artifacts `docs/KURULUM-OFFLINE.md`](https://github.com/smartmessage/platform-artifacts/blob/main/docs/KURULUM-OFFLINE.md) |
| Ortak tier runbook'u (K8s-first, smp-sre bootstrap) | [platform-artifacts `docs/INSTALL-ORDER.md`](https://github.com/smartmessage/platform-artifacts/blob/main/docs/INSTALL-ORDER.md) |
| Offline bundle → Harbor detayı | [platform-artifacts `docs/KURULUM-OFFLINE.md`](https://github.com/smartmessage/platform-artifacts/blob/main/docs/KURULUM-OFFLINE.md) |

- Artifact/mirror değişkenleri (bu repoda): [`playbooks/group_vars/all/registries.yml`](playbooks/group_vars/all/registries.yml)

> ⚠️ Aşağıdaki "Hızlı Başlangıç" tek tek playbook'ları gösterir; **gerçek kurulum sırası için yukarıdaki doküman(lar)ı izle** (data-layer'dan önce K8s + Vault gelir).

## Hizli Baslangic

```bash
# 1. Ansible collections kur
ansible-galaxy collection install -r requirements.yml

# 2. Preflight check (baglanti/ortam testi)
ansible-playbook -i customers/dev/data.yml playbooks/preflight.yml

# 3. Data katmani (PG, Mongo, RMQ, Redis, Dragonfly, SeaweedFS ... + opsiyonel Oracle/MSSQL/...)
ansible-playbook -i customers/dev/data.yml playbooks/site.yml

# 4. Opsiyonel servisler (inventory'de grup varsa)
ansible-playbook -i customers/dev/data.yml playbooks/site.yml --tags oracle --limit oracle
ansible-playbook -i customers/dev/data.yml playbooks/site.yml --tags mssql  --limit mssql

# 5. API Gateway
ansible-playbook -i customers/dev/apigateway.yml playbooks/apigateway.yml

# 6. API Gateway HA (musteri prod - 2 node active/passive + VIP)
ansible-playbook -i customers/zurich/apigateway.yml playbooks/apigateway.yml

# 7. Kubernetes cluster
ansible-playbook -i customers/dev/k8s.yml playbooks/kubernetes.yml

# 8. Sadece exporter'lar
ansible-playbook -i customers/dev/data.yml playbooks/exporters.yml

# 9. Sadece sertifika dagitimi
ansible-playbook -i customers/dev/data.yml playbooks/certificates.yml
```

## Secici Calistirma (Tags)

```bash
# Data layer
--tags postgresql          # Sadece PostgreSQL
--tags mongodb             # Sadece MongoDB
--tags rabbitmq            # Sadece RabbitMQ
--tags cache               # Redis + Dragonfly
--tags seaweedfs           # SeaweedFS
--tags oracle              # Oracle 23ai (opsiyonel)
--tags mssql               # MSSQL 2025 (opsiyonel)
--tags ibmmq               # IBM MQ (opsiyonel)
--tags kafka               # Apache Kafka (opsiyonel)
--tags spark               # Apache Spark (opsiyonel)
--tags clickhouse          # ClickHouse (opsiyonel)
--tags exporters           # Sadece exporter'lar
--tags certificates,tls    # Sadece sertifikalar

# API Gateway
--tags nginx               # Nginx kurulumu + config
--tags apigateway          # Gateway rolu
--tags keepalived          # Keepalived HA (advanced mode)

# Kubernetes
--tags prereqs             # OS hazirlik (swap off, kernel modules)
--tags containerd          # Container runtime
--tags master              # Control plane init/join
--tags worker              # Worker join
--tags cni                 # CNI plugin (Calico/Cilium/Flannel)
--tags helm                # Helm kurulumu
```

## Adlandirma Konvansiyonu

**Inventory host key formati:** `<env>-<dc>-<role>-<nn>` (lowercase)

- `env`: `dev`, `uat`, `prd`, veya musteri kodu (`zrh` ...)
- `dc`: 1 harf DC kodu — `x` = SmartMessage internal DC, `y` = SM PROD DC, musteri kendi DC'si (zurich: `y`)
- `role` (4 harf): `psql`, `mong`, `rbmq`, `rdis`, `drgf`, `swfs`, `nfss`, `etcd`, `kubm`, `kubw`, `msql`, `orcl`, `ibmq`, `kfka`, `sprk`, `clch`, `apgw`, `sftp`
- `nn`: iki haneli sira numarasi

Ornek: `dev-x-psql-01`, `uat-x-apgw-02`, `prd-y-kubm-03`, `zrh-y-mong-01`

VM'in gercek hostname'i (vCenter'da) farkli olabilir; inventory key sadece Ansible icin.

## Proje Yapisi

```
SM.Ansible/
├── ansible.cfg              # Ansible konfigurasyon
├── requirements.yml         # Galaxy collection'lar
├── server_ips.json          # Inventory jeneratoru kaynagi
├── group_vars/
│   ├── all/
│   │   ├── main.yml         # Global degiskenler (TLS, tuning, timezone)
│   │   └── versions.yml     # Pinned component versions (single source of truth)
│   ├── basic.yml            # Single instance per service defaults
│   └── advanced.yml         # HA cluster per service defaults
├── certs/
│   ├── wildcard.aka.sm.*             # GoDaddy *.aka.sm
│   ├── wildcard.smartmessage.com.*   # GoDaddy *.smartmessage.com
│   ├── godaddy-intermediate.crt     # GoDaddy Intermediate CA
│   ├── ca.crt / ca.key              # Internal Root CA
│   └── {service}.{env}.smp.*        # Servis bazli sertifikalar
├── scripts/
│   ├── inject-inventory.sh   # LEGACY — eski inventory/ layout'unu hedefler, migration gerekli (script header'ina bak)
│   ├── vault-pki-setup.sh    # Vault PKI two-tier CA kurulum
│   ├── validate-basic.sh     # Basic mode servis dogrulama
│   ├── validate-advanced.sh  # Advanced (cluster) mode dogrulama
│   └── generate-local-certs.sh
├── playbooks/
│   ├── common.yml           # OS hazirlik (tum host'lar)
│   ├── certificates.yml     # TLS sertifika dagitimi (static/vault)
│   ├── sql.yml              # PostgreSQL + Oracle + MSSQL (+ exporters)
│   ├── mq.yml               # RabbitMQ + IBM MQ + Kafka (+ exporters)
│   ├── nosql.yml            # MongoDB + Redis + Dragonfly (+ exporters)
│   ├── storage.yml          # SeaweedFS (NFS 2026-04-20'de kaldirildi)
│   ├── bigdata.yml          # Spark + ClickHouse (+ exporters)
│   ├── site.yml             # Hepsi (sql+mq+nosql+storage+bigdata import)
│   ├── apigateway.yml       # Nginx API Gateway (+ Keepalived)
│   ├── kubernetes.yml       # K8s cluster (RKE2)
│   ├── exporters.yml        # Sadece exporter'lar (service'lere dokunmadan)
│   ├── vault-certificates.yml  # Vault PKI sertifika issue
│   ├── vault-bootstrap.yml  # Vault init/unseal/PKI setup
│   ├── preflight.yml        # Baglanti/ortam testi
│   └── hostname-rename.yml  # Host adi degistirme
├── docs/
│   └── reference/
│       └── apigateway/      # Eski/arsiv Nginx snapshot'lari
├── customers/               # TUM ortamlar (SM internal + musteri) bu agacta
│   ├── dev/                 # SM internal dev (basic)
│   ├── uat/                 # SM internal UAT
│   ├── prod/                # SM PROD
│   ├── prod-dl/             # SM PROD data layer
│   ├── prod-mta/            # SM PROD MTA
│   └── <customer>/          # zurich, albaraka, isbank, migros, vakifkatilim
│       ├── data.yml         # inventory (data layer)
│       ├── apigateway.yml
│       ├── k8s.yml
│       ├── group_vars/
│       ├── host_vars/
│       └── docs/            # Ortam dokumantasyonu (orn. ZRH-*.md)
└── roles/
    ├── common/              # OS tuning, firewall, NTP, DNS
    ├── certificates/        # Static TLS sertifika dagitimi
    ├── vault-certificates/  # Vault PKI sertifika issue
    ├── vault-bootstrap/     # Vault init + PKI setup
    ├── kubernetes/          # RKE2 cluster
    ├── nginx/               # API Gateway + CDN + Stream proxy + HA
    ├── postgresql/          # Single + Patroni HA
    ├── mongodb/             # Single + ReplicaSet
    ├── rabbitmq/            # Single + Cluster
    ├── redis/               # Single + Sentinel
    ├── dragonfly/           # Single (Redis-compat)
    ├── seaweedfs/           # Single + Distributed
    ├── oracle/              # Oracle 23ai Free
    ├── mssql/               # MSSQL 2025
    ├── ibmmq/               # IBM MQ
    ├── kafka/               # Apache Kafka
    ├── spark/               # Apache Spark
    ├── clickhouse/          # ClickHouse
    ├── etcd/                # Dedicated etcd (Patroni DCS)
    ├── node-exporter/       # OS metrikleri
    ├── postgres-exporter/   # PG metrikleri
    ├── mongodb-exporter/    # Mongo metrikleri
    ├── redis-exporter/      # Redis/Dragonfly metrikleri
    ├── rabbitmq-exporter/   # RMQ metrikleri (built-in plugin)
    ├── mssql-exporter/
    ├── oracle-exporter/
    ├── ibmmq-exporter/
    ├── kafka-exporter/      # JMX exporter
    └── spark-exporter/
```

## Rol Detaylari

### Data Layer

| Rol | Versiyon | Basic | Advanced | Port |
|-----|----------|-------|----------|------|
| PostgreSQL | 18 | Single | Patroni HA (etcd) | 5432, 8008 |
| MongoDB | 8.0 | Single | ReplicaSet | 27017 |
| RabbitMQ | 4.2 (Erlang 27) | Single | Cluster | 5672, 5671, 15672 |
| Redis | 8.0.6 | Single | Sentinel | 6379 |
| Dragonfly | 1.37.2 | Single | — | 6379 |
| SeaweedFS | 4.17 | Single | Distributed | 9333, 8080, 8888, 8333 |
| Oracle | 23ai Free | Single | — | 1521 |
| MSSQL | 2025 (RTM-CU3) | Single | — | 1433 |
| IBM MQ | 9.4.5 | Single | — | 1414, 9443 |
| Kafka | 4.0.0 | Single | Cluster | 9092, 9093 |
| Spark | 3.5.8 | Single | Cluster | 7077, 8080 |
| ClickHouse | LTS | Single | — | 9000, 8123 |

### Nginx API Gateway

| Ozellik | Basic | Advanced (HA) |
|---------|-------|---------------|
| Reverse Proxy | ✓ | ✓ |
| TLS Termination | ✓ | ✓ |
| CDN Proxy Cache | ✓ | ✓ |
| Stream Proxy (SMTP) | ✓ | ✓ |
| Keepalived VIP | — | ✓ (active/passive) |
| Consistent Hash (chash) | ✓ | ✓ |
| WebSocket | ✓ | ✓ |
| CORS | ✓ | ✓ |

### Kubernetes

| Ozellik | Aciklama |
|---------|----------|
| Kurulum | RKE2 |
| Runtime | containerd (systemd cgroup) |
| CNI | Calico (default), Cilium, Flannel |
| Topoloji | Basic: 1M + 3W, Advanced: 3M + 3+W |
| HA | Advanced mode: multi-master + stacked etcd |
| Ek | Helm 3, metrics-server |

### Vault PKI

| Ozellik | Aciklama |
|---------|----------|
| Mimari | Two-tier CA (Root → Intermediate) |
| Roller | data-cluster-svr-cli, data-server-only, data-client-only, kestrel-app, ingress-tls |
| TTL | 90 gun (cert), 5 yil (intermediate CA), 25 yil (root CA) |
| SAN | Otomatik K8s DNS + IP SAN uretimi |

## Exporter Portlari

| Exporter | Port | Kaynak |
|----------|------|--------|
| node_exporter | 9100 | prometheus/node_exporter |
| postgres_exporter | 9187 | prometheus-community/postgres_exporter |
| mongodb_exporter | 9216 | percona/mongodb_exporter |
| redis_exporter | 9121 | oliver006/redis_exporter |
| rabbitmq | 15692 | Built-in rabbitmq_prometheus plugin |
| mssql_exporter | 9399 | burningalchemist/sql_exporter |
| oracle_exporter | 9161 | iamseth/oracledb_exporter |
| ibmmq_exporter | 9157 | ibm-messaging/mq-metric-samples |
| kafka_jmx_exporter | 7071 | prometheus/jmx_exporter |

## Ortam Envanteri

Tum ortamlar `customers/<name>/` altindadir (eski `inventory/<env>/` agaci kaldirildi).

| Ortam | Inventory | Icerik | Durum |
|-------|-----------|--------|-------|
| Dev | `customers/dev/` | `data.yml` + `apigateway.yml` + `k8s.yml` | Aktif (SM internal) |
| UAT | `customers/uat/` | `data.yml` + `apigateway.yml` + `k8s.yml` | Aktif (SM internal) |
| Prod | `customers/prod/` | `data.yml` + `apigateway.yml` + `k8s.yml` | Aktif (SM PROD) |
| Prod-DL / Prod-MTA | `customers/prod-dl/`, `customers/prod-mta/` | `data.yml` (+ `k8s.yml`) | Aktif (SM PROD) |
| Zurich | `customers/zurich/` | `data.yml` + `apigateway.yml` + `k8s.yml` + `docs/` | Aktif (musteri prod) |
| Diger musteriler | `customers/albaraka/`, `customers/isbank/`, `customers/migros/`, `customers/vakifkatilim/` | ortama gore degisir | Musteri teslimatlari |

## Gereksinimler

- Ansible >= 2.14
- Python 3.9+
- Hedef OS: Rocky Linux 9.x / RHEL 9.x
- SSH root erisimi
