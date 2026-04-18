Prod data katmanı kurulum komutları — sırayla çalıştır:

0. Başlamadan önce — bağlantı testi

cd /home/mkanus/smartmessage.inc/clients/00-installing-dependencies/01-data-layer-installing/sm.ansible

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
