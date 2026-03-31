# SM.Ansible - SmartMessage Infrastructure Automation

SmartMessage platformunun tum altyapi katmanlarini kuran Ansible projesidir:
- **Data Layer**: PostgreSQL, MongoDB, RabbitMQ, Redis, Dragonfly, SeaweedFS, Oracle, MSSQL
- **API Gateway**: Nginx reverse proxy (basic + HA/Keepalived)
- **Kubernetes**: kubeadm tabanli K8s cluster (N master + X worker)
- **TLS/PKI**: Static sertifika + HashiCorp Vault PKI entegrasyonu
- **Monitoring**: Prometheus exporter'lar (node, PG, Mongo, Redis, RMQ)

## Deployment Modlari

| Mod | Ortam | Aciklama |
|-----|-------|----------|
| **Basic** | Dev, Test | Tek node, tum servisler ayni makinede |
| **Advanced** | UAT, Prod | Cluster/HA: Patroni, ReplicaSet, RMQ Cluster, Sentinel, Keepalived |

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

## Hizli Baslangic

```bash
# 1. Ansible collections kur
ansible-galaxy collection install -r requirements.yml

# 2. Preflight check (baglanti/ortam testi)
ansible-playbook -i inventory/dev/hosts.yml playbooks/preflight.yml

# 3. Data katmani (PG, Mongo, RMQ, Redis, Dragonfly, SeaweedFS)
ansible-playbook -i inventory/dev/hosts.yml playbooks/data-layer.yml

# 4. Oracle + MSSQL (STG)
ansible-playbook -i inventory/stg/hosts.yml playbooks/data-layer.yml --tags oracle
ansible-playbook -i inventory/stg/hosts.yml playbooks/data-layer.yml --tags mssql

# 5. Nginx API Gateway
ansible-playbook -i inventory/dev/hosts.yml playbooks/gateway.yml

# 6. Nginx HA (UAT - 2 node active/passive + VIP)
ansible-playbook -i inventory/uat-gw/hosts.yml playbooks/gateway.yml

# 7. Kubernetes cluster
ansible-playbook -i inventory/dev-k8s/hosts.yml playbooks/kubernetes.yml

# 8. Sadece exporter'lar
ansible-playbook -i inventory/dev/hosts.yml playbooks/exporters.yml

# 9. Sadece sertifika dagitimi
ansible-playbook -i inventory/dev/hosts.yml playbooks/certificates.yml
```

## Secici Calistirma (Tags)

```bash
# Data layer
--tags postgresql          # Sadece PostgreSQL
--tags mongodb             # Sadece MongoDB
--tags rabbitmq            # Sadece RabbitMQ
--tags cache               # Redis + Dragonfly
--tags seaweedfs           # SeaweedFS
--tags oracle              # Oracle 23ai
--tags mssql               # MSSQL 2025
--tags exporters           # Sadece exporter'lar
--tags certificates,tls    # Sadece sertifikalar

# Gateway
--tags nginx               # Nginx kurulumu + config
--tags keepalived          # Keepalived HA

# Kubernetes
--tags prereqs             # OS hazirlik (swap off, kernel modules)
--tags containerd          # Container runtime
--tags master              # Control plane init/join
--tags worker              # Worker join
--tags cni                 # CNI plugin (Calico/Cilium/Flannel)
--tags helm                # Helm kurulumu
```

## Proje Yapisi

```
SM.Ansible/
├── ansible.cfg              # Ansible konfigurasyon
├── requirements.yml         # Galaxy collection'lar
├── group_vars/
│   ├── all.yml              # Global degiskenler (versiyonlar, TLS, tuning)
│   ├── basic.yml            # Single node defaults
│   └── advanced.yml         # Cluster/HA defaults
├── inventory/
│   ├── dev/hosts.yml        # Dev data layer (basic)
│   ├── dev-k8s/hosts.yml    # Dev K8s cluster (1M + 3W)
│   ├── stg/hosts.yml        # STG - Oracle + MSSQL
│   ├── uat/hosts.yml        # UAT data layer (advanced)
│   ├── uat-gw/hosts.yml     # UAT API Gateway (HA, VIP)
│   ├── prod/hosts.yml       # Prod data layer (advanced)
│   └── prod-k8s/hosts.yml   # Prod K8s cluster (3M + NW, HA)
├── certs/
│   ├── wildcard.aka.sm.*             # GoDaddy *.aka.sm
│   ├── wildcard.smartmessage.com.*   # GoDaddy *.smartmessage.com
│   ├── godaddy-intermediate.crt     # GoDaddy Intermediate CA
│   ├── ca.crt / ca.key              # Internal Root CA
│   └── {service}.{env}.smp.*        # Servis bazli sertifikalar
├── scripts/
│   └── vault-pki-setup.sh   # Vault PKI two-tier CA kurulum scripti
├── playbooks/
│   ├── data-layer.yml       # Data katmani (8 servis)
│   ├── gateway.yml          # Nginx API Gateway
│   ├── kubernetes.yml       # K8s cluster (kubeadm)
│   ├── exporters.yml        # Prometheus exporter'lar
│   ├── certificates.yml     # Static sertifika dagitimi
│   ├── vault-certificates.yml  # Vault PKI sertifika
│   └── preflight.yml        # Baglanti/ortam testi
└── roles/
    ├── common/              # OS tuning, firewall, NTP, DNS
    ├── certificates/        # Static TLS sertifika dagitimi
    ├── vault-certificates/  # Vault PKI sertifika issue
    ├── kubernetes/          # kubeadm cluster (N master + X worker)
    ├── nginx/               # API Gateway + CDN + Stream proxy + HA
    ├── postgresql/          # Single + Patroni HA
    ├── mongodb/             # Single + ReplicaSet
    ├── rabbitmq/            # Single + Cluster
    ├── redis/               # Single + Sentinel
    ├── dragonfly/           # Single (Redis-compat)
    ├── seaweedfs/           # Single + Distributed
    ├── oracle/              # Oracle 23ai Free
    ├── mssql/               # MSSQL 2025
    ├── node-exporter/       # OS metrikleri
    ├── postgres-exporter/   # PG metrikleri
    ├── mongodb-exporter/    # Mongo metrikleri
    ├── redis-exporter/      # Redis/Dragonfly metrikleri
    └── rabbitmq-exporter/   # RMQ metrikleri (built-in plugin)
```

## Rol Detaylari

### Data Layer

| Rol | Versiyon | Basic | Advanced | Port |
|-----|----------|-------|----------|------|
| PostgreSQL | 17 | Single | Patroni HA (etcd) | 5432, 8008 |
| MongoDB | 8.0 | Single | ReplicaSet | 27017 |
| RabbitMQ | 4.2 (Erlang 27) | Single | Cluster | 5672, 5671, 15672 |
| Redis | 8.0.6 | Single | Sentinel | 6379 |
| Dragonfly | 1.37.2 | Single | — | 6379 |
| SeaweedFS | 4.17 | Single | Distributed | 9333, 8080, 8888, 8333 |
| Oracle | 23ai Free | Single | — | 1521 |
| MSSQL | 2025 (RTM-CU3) | Single | — | 1433 |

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
| Kurulum | kubeadm tabanli |
| Runtime | containerd (systemd cgroup) |
| CNI | Calico (default), Cilium, Flannel |
| Topoloji | N master + X worker |
| HA | Multi-master + stacked etcd |
| Proxy | IPVS mode |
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

## Ortam Envanteri

| Ortam | Inventory | Sunucular | Durum |
|-------|-----------|-----------|-------|
| Dev Data | `inventory/dev/` | smdev-data-01, smdev-drgf-01, smdev-swfs-01, smdev-gw-01 | Aktif |
| Dev K8s | `inventory/dev-k8s/` | 1 master (10.111.46.60) + 3 worker (61-63) | Aktif |
| STG | `inventory/stg/` | smstg-ora01 (Oracle), smstg-sql01 (MSSQL) | Aktif |
| UAT GW | `inventory/uat-gw/` | 2 node HA (10.111.68.83-84), VIP 10.111.46.230 | Aktif |
| Prod K8s | `inventory/prod-k8s/` | 3 master + N worker (HA) | Template |

## Gereksinimler

- Ansible >= 2.14
- Python 3.9+
- Hedef OS: Rocky Linux 9.x / RHEL 9.x
- SSH root erisimi
