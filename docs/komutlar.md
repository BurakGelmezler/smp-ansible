Prod data katmanı kurulum komutları — sırayla çalıştır:

0. Başlamadan önce — bağlantı testi

cd /home/mkanus/smartmessage.inc/clients/00-installing-dependencies/01-data-layer-installing/smp-ansible

# Tüm prod host'larına ping
ansible -i inventory/prod/data.yml all -m ping

# Hangi host'lar var, kontrol et
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml --list-hosts

1. OS Hazırlık (tüm sunucular)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags common

2. TLS Sertifikaları (tüm sunucular)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags certificates

3. PostgreSQL (Patroni Cluster)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags postgresql \
  --limit postgresql

4. MongoDB (ReplicaSet)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags mongodb \
  --limit mongodb

5. RabbitMQ (Cluster)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags rabbitmq \
  --limit rabbitmq

6. Redis (Sentinel)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags redis \
  --limit redis

7. Opsiyonel: Oracle / MSSQL / IBM MQ / Kafka / Spark / ClickHouse
# Inventory'de ilgili grup tanımlıysa kurulur; tanımlı değilse atlanır.
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags oracle --limit oracle
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags mssql --limit mssql

8. Prometheus Exporters (tüm servisler)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags exporters

9. API Gateway (Nginx + Keepalived HA)
ansible-playbook -i inventory/prod/apigateway.yml playbooks/apigateway.yml

10. Kubernetes Cluster
ansible-playbook -i inventory/prod/k8s.yml playbooks/kubernetes.yml

11. Tümünü tek seferde çalıştırmak istersen
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml

# Önce ne yapacağını gör (gerçek kurulum yapmaz)
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags postgresql --check

# Detaylı log
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags postgresql -v

# Belirli bir host'a sınırla
ansible-playbook -i inventory/prod/data.yml playbooks/site.yml \
  --tags postgresql --limit prd-y-psql-01

Önerilen sıra: common → certificates → postgresql → mongodb → rabbitmq → redis → (opsiyoneller) → exporters → apigateway → k8s

Her adımdan sonra bir sonrakine geçmeden önce servisi doğrulamak istersen scripts/validate-advanced.sh scriptini de kullanabilirsin.

---

# DEV upgrade + GHCR mirror E2E test

Dev inventory `use_internal_mirror: true` modunda — tüm artifact'lar
`ghcr.io/smartmessage` GHCR OCI artifact'larından iniyor (upstream'e hiç
gitmiyor).

## Ön hazırlık

```bash
# 1. GHCR PAT'ı env var olarak ayarla (GitHub → Settings → Developer settings →
#    Personal access tokens, read:packages scope). DEĞERİ BURAYA YAZMA —
#    repo'ya commit'leme; vault.yml veya shell history'den oku.
export GITHUB_TOKEN="<github-pat-read-packages>"

# 2. Ansible collections güncel mi kontrol
ansible-galaxy collection install -r requirements.yml --force
```

## Dry-run (önce ne yapacağını gör)

```bash
# Tüm data katmanı — dry-run
ansible-playbook -i inventory/dev/data.yml playbooks/site.yml \
  --check --diff

# Sadece node_exporter — hızlı test (en küçük component)
ansible-playbook -i inventory/dev/data.yml playbooks/site.yml \
  --tags exporters --limit postgresql \
  --check --diff -v
```

Dry-run çıktısında "Pull node_exporter from GHCR" task'ında registry'nin
`ghcr.io/smartmessage/node_exporter:...` (air-gap'te `artifact_base_url`'in
Harbor projesi) olduğunu doğrula. Upstream değil.

## Gerçek kurulum (dev'i upgrade et)

```bash
# Tek servis testi (en güvenli başlangıç — node_exporter)
ansible-playbook -i inventory/dev/data.yml playbooks/site.yml \
  --tags exporters

# Sonra tüm data katmanı
ansible-playbook -i inventory/dev/data.yml playbooks/site.yml

# API Gateway
ansible-playbook -i inventory/dev/apigateway.yml playbooks/apigateway.yml

# K8s
ansible-playbook -i inventory/dev/k8s.yml playbooks/kubernetes.yml
```

## Upstream'e geri dön (sorun çıkarsa)

```bash
# Env var ile per-run override
ansible-playbook -i inventory/dev/data.yml playbooks/site.yml \
  -e use_internal_mirror=false
```

veya `inventory/dev/data.yml`'de `use_internal_mirror: true` satırını yoruma al.

## Beklenen bump'lar (2026-04-19)

Dev upgrade ile şu sürümler yüklenir (group_vars/all/versions.yml):

| Servis | Eski | Yeni |
|---|---|---|
| node_exporter | 1.10.2 | 1.11.1 |
| mongodb_exporter | 0.49.0 | 0.50.0 |
| etcd | 3.5.21 | **3.6.10** ⚠ storage format |
| dragonfly | 1.37.2 | 1.38.0 |
| seaweedfs | 4.17 | 4.20 |
| kafka | 4.0.0 | 4.2.0 |
| redis | 8.0.6 | 8.6.2 |
| clickhouse | 26.3.4 | 26.3.9 |
| erlang | 27 | **28** ⚠ RabbitMQ compat |
| mssql_jdbc | 12.8 | 13.4 |
| + 15 diğer bump | | |

⚠ MAJOR bump'lar: erlang (RabbitMQ başarısızlığı riski), etcd (cluster re-init gerekebilir), vault (2.0 API), helm (v4), spark_pandas (Python 3.0).
