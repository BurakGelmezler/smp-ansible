# SM.Ansible - SmartMessage Data Layer Automation

SmartMessage platformunun data katmanini (PostgreSQL, MongoDB, RabbitMQ, Redis, Dragonfly, SeaweedFS) ve Prometheus exporter'larini kuran Ansible projesdir.

## Deployment Modlari

| Mod | Ortam | Aciklama |
|-----|-------|----------|
| **Basic** | Dev, Test | Tek node, tum servisler ayni makinede |
| **Advanced** | UAT, Prod | Cluster/HA: Patroni, ReplicaSet, RMQ Cluster, Sentinel |

## TLS

- Tum servisler SSL + noSSL destekler (ayni anda)
- Sertifikalar `certs/generate-multi-env-tls_v3.ps1` ile uretilir
- Ortam mapping: `sandbox` (dev/uat/stg), `prod`
- Mevcut sertifikalar `certs/smart-tls-extracted/smart-tls/` altinda

## Hizli Baslangic

```bash
# 1. Ansible collections kur
ansible-galaxy collection install -r requirements.yml

# 2. Preflight check (baglanti/ortam testi)
ansible-playbook -i inventory/dev/hosts.yml playbooks/preflight.yml

# 3. Tum data katmanini kur
ansible-playbook -i inventory/dev/hosts.yml playbooks/data-layer.yml

# 4. Sadece exporter'lar
ansible-playbook -i inventory/dev/hosts.yml playbooks/exporters.yml

# 5. Sadece sertifika dagitimi
ansible-playbook -i inventory/dev/hosts.yml playbooks/certificates.yml
```

## Secici Calistirma (Tags)

```bash
# Sadece PostgreSQL
ansible-playbook -i inventory/uat/hosts.yml playbooks/data-layer.yml --tags postgresql

# Sadece Redis + Dragonfly
ansible-playbook -i inventory/uat/hosts.yml playbooks/data-layer.yml --tags cache

# Sadece exporter'lar
ansible-playbook -i inventory/uat/hosts.yml playbooks/data-layer.yml --tags exporters
```

## Proje Yapisi

```
SM.Ansible/
├── ansible.cfg              # Ansible konfigurasyon
├── requirements.yml         # Galaxy collection'lar
├── group_vars/
│   ├── all.yml              # Global degiskenler
│   ├── basic.yml            # Single node defaults
│   └── advanced.yml         # Cluster defaults
├── inventory/
│   ├── dev/hosts.yml        # Dev (basic)
│   ├── uat/hosts.yml        # UAT (advanced)
│   └── prod/hosts.yml       # Prod (advanced)
├── certs/
│   ├── generate-multi-env-tls_v3.ps1  # Cert uretici (PowerShell)
│   └── smart-tls-extracted/           # Uretilmis sertifikalar
├── playbooks/
│   ├── data-layer.yml       # Tum data katmani
│   ├── exporters.yml        # Sadece exporter'lar
│   ├── certificates.yml     # Sadece sertifika dagitimi
│   └── preflight.yml        # Baglanti/ortam testi
└── roles/
    ├── common/              # OS tuning, firewall, NTP
    ├── certificates/        # TLS sertifika dagitimi
    ├── postgresql/          # Single + Patroni HA
    ├── mongodb/             # Single + ReplicaSet
    ├── rabbitmq/            # Single + Cluster
    ├── redis/               # Single + Sentinel
    ├── dragonfly/           # Single (Redis-compat)
    ├── seaweedfs/           # Single + Distributed
    ├── node-exporter/       # OS metrikleri
    ├── postgres-exporter/   # PG metrikleri
    ├── mongodb-exporter/    # Mongo metrikleri
    ├── redis-exporter/      # Redis/Dragonfly metrikleri
    └── rabbitmq-exporter/   # RMQ metrikleri (built-in plugin)
```

## Exporter Portlari

| Exporter | Port | Kaynak |
|----------|------|--------|
| node_exporter | 9100 | prometheus/node_exporter |
| postgres_exporter | 9187 | prometheus-community/postgres_exporter |
| mongodb_exporter | 9216 | percona/mongodb_exporter |
| redis_exporter | 9121 | oliver006/redis_exporter |
| rabbitmq | 15692 | Built-in rabbitmq_prometheus plugin |

## Gereksinimler

- Ansible >= 2.14
- Python 3.9+
- Hedef OS: Rocky Linux 9.x / RHEL 9.x
- SSH root erisimi
