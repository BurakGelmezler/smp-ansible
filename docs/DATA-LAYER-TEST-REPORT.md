# SmartMessage Infrastructure - Ansible Otomasyon Raporu

**Tarih:** 2026-04-01
**Hazirlayan:** Oguz Kucukbarak (DSI Ekip Lideri)
**Durum:** Tamamlandi
**Repo:** `devops-team/smp-ansible`

---

## Ozet

SmartMessage platformunun tum altyapi katmanlarini (data layer, API gateway, Kubernetes, TLS/PKI) otomatik kuran Ansible projesi gelistirildi, test edildi ve uretim ortamina deploy edildi.

## Kapsam

### Desteklenen Bilesenler

| # | Katman | Servis | Surum | Basic | Advanced (HA) |
|---|--------|--------|-------|-------|---------------|
| 1 | Data | PostgreSQL | 17 | Single | Patroni HA (etcd) |
| 2 | Data | MongoDB | 8.0 | Single | ReplicaSet |
| 3 | Data | RabbitMQ | 4.2 (Erlang 27) | Single | Cluster |
| 4 | Data | Redis | 8.0.6 | Single | Sentinel |
| 5 | Data | Dragonfly | 1.37.2 | Single | — |
| 6 | Data | SeaweedFS | 4.17 | Single | Distributed |
| 7 | Data | Oracle | 23ai Free | Single | — |
| 8 | Data | MSSQL | 2025 (RTM-CU3) | Single | — |
| 9 | Gateway | Nginx | 1.29.7 (mainline) | Single | Keepalived HA (VIP) |
| 10 | K8s | Kubernetes | 1.32 | 1M+NW | 3M+NW (HA) |
| 11 | TLS | Static Certs | — | ✓ | ✓ |
| 12 | TLS | Vault PKI | — | ✓ | ✓ |
| 13 | Mon | Prometheus Exporters | — | ✓ | ✓ |

### Ek Bilesenler
- **SmartMessage Internal CA** — RSA 4096-bit, 25 yil gecerli (2051)
- **GoDaddy Wildcard Sertifikalar** — `*.aka.sm` (test), `*.smartmessage.com` (prod)
- **HashiCorp Vault PKI** — Two-tier CA (Root → Intermediate), 5 role
- **Node/Redis/PG/Mongo/RMQ Exporter** — Prometheus metrikleri

---

## Tamamlanan Isler (Kronolojik)

### Faz 1: Data Layer Rolleri (2026-03-28)

| Is | Detay | Sonuc |
|----|-------|-------|
| Common role | OS tuning, sysctl, ulimits, firewall, NTP, DNS | ✅ |
| PostgreSQL role | PG 17, Patroni HA, etcd DCS, TLS | ✅ |
| MongoDB role | Mongo 8.0, ReplicaSet, TLS (PEM) | ✅ |
| RabbitMQ role | RMQ 4.2, Cluster, 20 plugin, TLS | ✅ |
| Redis role | Redis 8.0.6 (source build), Sentinel, TLS | ✅ |
| Dragonfly role | RPM install, TLS, password auth | ✅ |
| SeaweedFS role | Binary install, distributed mode, HTTPS | ✅ |
| Certificates role | Static cert distribution, CA trust | ✅ |
| Exporter roles | node, postgres, mongodb, redis, rabbitmq | ✅ |

**Test Sonucu (Basic):** 298 ok, 167 changed, 0 failed — 32/32 test passed
**Test Sonucu (Advanced):** 3-node cluster, Patroni 3/3, MongoDB RS 3/3

### Faz 2: Oracle + MSSQL (2026-03-29)

| Is | Detay | Sonuc |
|----|-------|-------|
| Oracle role | 23ai Free, expect-based interactive configure | ✅ |
| MSSQL role | 2025 RTM-CU3, SA password, agent enabled | ✅ |
| OL9 repo conflict fix | `dnf config-manager --set-disabled ol9_appstream` | ✅ |
| Jinja/Tcl syntax fix | Expect script → ayri template dosyasi | ✅ |
| STG Oracle deploy | SMSTG-ORA01 (10.111.46.106), v23.7.0.25.01 | ✅ |
| STG MSSQL deploy | SMSTG-SQL01 (10.111.46.104), v17.0.4025.3 | ✅ |

### Faz 3: Vault PKI Entegrasyonu (2026-03-30)

| Is | Detay | Sonuc |
|----|-------|-------|
| `cert_provider` degiskeni | `static` / `vault` secimi, tum playbook'larda | ✅ |
| vault-certificates role | Vault API ile cert issue, K8s SAN destegi | ✅ |
| vault-pki-setup.sh | Root CA + Intermediate CA + 5 role kurulum scripti | ✅ |
| PKI rolleri | data-cluster-svr-cli, data-server-only, data-client-only, kestrel-app, ingress-tls | ✅ |
| Nginx frontend cert | `ingress-tls` Vault role, wildcard domain destegi | ✅ |

### Faz 4: Nginx API Gateway (2026-03-30)

| Is | Detay | Sonuc |
|----|-------|-------|
| Nginx role | Mainline install, reverse proxy, upstream, vhost template | ✅ |
| CDN proxy cache | Disk cache (10GB), 365d TTL, X-Cache-Status header | ✅ |
| Stream proxy | SMTP port 25/465/587 → K8s NodePort | ✅ |
| Consistent hash | `chash` by X-Channel-Request (Connect servisleri) | ✅ |
| WebSocket | `/connect/monitor/` upgrade desteği | ✅ |
| CORS | Configurable per-vhost | ✅ |
| Self-signed fallback | On-prem musteriler icin otomatik self-signed | ✅ |
| 3-tier TLS strategy | Static cert → Vault cert → Self-signed | ✅ |

### Faz 5: UAT API Gateway HA Deploy (2026-03-31)

| Is | Detay | Sonuc |
|----|-------|-------|
| UAT inventory | 2 node, VIP 10.111.46.230, ens192 | ✅ |
| Keepalived HA | Active/passive, health check script | ✅ |
| Nginx 1.29.7 | Her iki node'da running | ✅ |
| VIP aktif | uat-apgw-01 (MASTER) | ✅ |
| DNS fix | `8.8.8.8` eklendi (internal DNS external resolve edemiyordu) | ✅ |
| Repo temizligi | Eski nginx-mainline, docker-ce-stable, override.conf | ✅ |
| Nginx repo fix | `centos` → `rhel` (Rocky 9 uyumlulugu) | ✅ |
| Stale config temizligi | `smp-reverse-proxy.conf` kalintisi | ✅ |

### Faz 6: GoDaddy Sertifikalari (2026-03-31)

| Is | Detay | Sonuc |
|----|-------|-------|
| `*.aka.sm` cert | GoDaddy wildcard, dev/UAT/test ortamlari | ✅ |
| `*.smartmessage.com` cert | GoDaddy wildcard, production | ✅ |
| GoDaddy Intermediate CA | `godaddy-intermediate.crt` | ✅ |
| Fullchain PEM | cert + intermediate → `.pem` | ✅ |
| Dev inventory fix | `wildcard.smartmessage.com` → `wildcard.aka.sm` | ✅ |
| UAT inventory fix | `wildcard.smartmessage.com` → `wildcard.aka.sm` | ✅ |
| UAT deploy | GoDaddy cert sunuculara deploy + nginx reload | ✅ |

### Faz 7: Kubernetes Role (2026-03-31)

| Is | Detay | Sonuc |
|----|-------|-------|
| kubernetes role | kubeadm tabanli, N master + X worker | ✅ |
| containerd | Docker CE repo, systemd cgroup driver | ✅ |
| kubeadm init | Template-based config, IPVS proxy mode | ✅ |
| Multi-master HA | `--upload-certs`, certificate key sharing | ✅ |
| Worker join | Auto join + label | ✅ |
| CNI | Calico (default), Cilium, Flannel secenekleri | ✅ |
| Helm 3 | Auto install | ✅ |
| Metrics server | Kubelet insecure TLS patch (internal) | ✅ |
| Dev K8s inventory | 1M (10.111.46.60) + 3W (61-63) | ✅ |
| Prod K8s inventory | 3M + NW template (HA) | ✅ |

---

## Deploy Edilen Ortamlar

### STG - Oracle + MSSQL

| Sunucu | IP | Servis | Surum | Port | Durum |
|--------|-----|--------|-------|------|-------|
| SMSTG-ORA01 | 10.111.46.106 | Oracle 23ai Free | 23.7.0.25.01 | 1521 | ✅ Running, FREEPDB1 aktif |
| SMSTG-SQL01 | 10.111.46.104 | MSSQL 2025 | 17.0.4025.3 | 1433 | ✅ Running, Agent aktif |

### UAT - API Gateway (HA)

| Sunucu | IP | Rol | Nginx | Keepalived | VIP |
|--------|-----|-----|-------|------------|-----|
| UAT-APGW-01 | 10.111.68.83 | MASTER | ✅ 1.29.7 | ✅ active | ✅ 10.111.46.230 |
| UAT-APGW-02 | 10.111.68.84 | BACKUP | ✅ 1.29.7 | ✅ active | Failover hazir |

**TLS:** GoDaddy `*.aka.sm` wildcard (gecerlilik: Sep 2026)

### Dev - K8s Cluster (Mevcut)

| Sunucu | IP | Rol | vCPU | RAM |
|--------|-----|-----|------|-----|
| LSDEV-KMSTR-01 | 10.111.46.60 | Master | 8 | 16 GB |
| LSDEV-KWRK-01 | 10.111.46.61 | Worker | 8 | 8 GB |
| LSDEV-KWRK-02 | 10.111.46.62 | Worker | 8 | 8 GB |
| LSDEV-KWRK-03 | 10.111.46.63 | Worker | 8 | 8 GB |

---

## Ansible Proje Yapisi

```
smp-ansible/
├── group_vars/
│   ├── all.yml              # Global (versiyonlar, TLS, tuning)
│   ├── basic.yml            # Single node defaults
│   └── advanced.yml         # Cluster/HA defaults
├── inventory/
│   ├── dev/                 # Dev data layer
│   ├── dev-k8s/             # Dev K8s cluster (1M+3W)
│   ├── stg/                 # STG Oracle + MSSQL
│   ├── uat-gw/              # UAT API Gateway HA
│   ├── prod-k8s/            # Prod K8s template (3M+NW)
│   └── test-*/              # Test ortamlari
├── playbooks/
│   ├── data-layer.yml       # Data katmani (8 servis)
│   ├── gateway.yml          # Nginx API Gateway
│   ├── kubernetes.yml       # K8s cluster (kubeadm)
│   ├── certificates.yml     # Static sertifika
│   ├── vault-certificates.yml  # Vault PKI
│   ├── exporters.yml        # Prometheus exporters
│   └── preflight.yml        # Baglanti testi
├── roles/                   # 20 rol
│   ├── common/              # OS prep
│   ├── certificates/        # Static TLS
│   ├── vault-certificates/  # Vault PKI
│   ├── kubernetes/          # kubeadm cluster
│   ├── nginx/               # API Gateway + HA
│   ├── postgresql/          # PG 17 + Patroni
│   ├── mongodb/             # Mongo 8.0 + RS
│   ├── rabbitmq/            # RMQ 4.2 + Cluster
│   ├── redis/               # Redis 8.0 + Sentinel
│   ├── dragonfly/           # Dragonfly
│   ├── seaweedfs/           # SeaweedFS
│   ├── oracle/              # Oracle 23ai
│   ├── mssql/               # MSSQL 2025
│   └── *-exporter/          # 5 exporter rolu
├── certs/                   # GoDaddy + Internal sertifikalar
└── scripts/                 # Vault PKI setup, validation
```

## Git Commit Gecmisi

| Commit | Aciklama |
|--------|----------|
| `ab29c59` | feat: add Kubernetes role (kubeadm N master + X worker) + update README |
| `07ef641` | feat: UAT API Gateway HA deployment + GoDaddy TLS certs |
| `b8be02e` | fix: update MSSQL default version to 2025 |
| `6f8671f` | fix: Oracle role OL9 repo conflict + expect template, add STG inventory |
| `c443263` | feat: integrate Vault PKI as certificate provider |
| `d1481d4` | feat: APISIX → Nginx migration with self-signed cert fallback |
| `3c1c522` | feat: add Nginx API Gateway role with keepalived HA |
| `f719147` | fix: correct versions in test report |
| `1c5746c` | feat: RabbitMQ 20-plugin config tested, trust_store fix |
| `116f608` | feat: Oracle 23ai Free role rewrite + RabbitMQ plugin update |
| `dbaf20d` | feat: add Oracle + MSSQL to data layer, PostgreSQL Patroni HA tested |
| `32e7ff0` | docs: comprehensive data layer test report (20/20 pass) |
| `8c06b18` | chore: enable TLS with nossl_fallback in test inventories |

## Exporter Portlari

| Exporter | Port | Kaynak |
|----------|------|--------|
| node_exporter | 9100 | prometheus/node_exporter |
| postgres_exporter | 9187 | prometheus-community/postgres_exporter |
| mongodb_exporter | 9216 | percona/mongodb_exporter |
| redis_exporter | 9121 | oliver006/redis_exporter |
| rabbitmq | 15692 | Built-in rabbitmq_prometheus plugin |

## K8s Secret Entegrasyonu (smp-helm)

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

---

_Bu rapor `devops-team/smp-ansible` reposundaki tum Ansible otomasyon calismasini kapsar._
