Prod data katmanı kurulum komutları — sırayla çalıştır:

0. Başlamadan önce — bağlantı testi

cd /home/mkanus/smartmessage.inc/clients/00-installing-dependencies/01-data-layer-installing/sm.ansible

# Tüm prod host'larına ping
ansible -i inventory/prod/hosts.yml all -m ping

# Hangi host'lar var, kontrol et
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml --list-hosts 

1. OS Hazırlık (tüm sunucular)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags common

2. TLS Sertifikaları (tüm sunucular)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags certificates

3. PostgreSQL (Patroni Cluster)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags postgresql \
  --limit postgresql

4. MongoDB (ReplicaSet)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags mongodb \
  --limit mongodb

5. RabbitMQ (Cluster)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags rabbitmq \
  --limit rabbitmq

6. Redis (Sentinel)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags redis \
  --limit redis

7. Prometheus Exporters (tüm servisler)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags exporters

8. Tümünü tek seferde çalıştırmak istersen
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml

# Önce ne yapacağını gör (gerçek kurulum yapmaz)
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags postgresql --check

# Detaylı log
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags postgresql -v

# Belirli bir host'a sınırla
ansible-playbook -i inventory/prod/hosts.yml playbooks/data-layer.yml \
  --tags postgresql --limit zrch-psql01
Önerilen sıra: common → certificates → postgresql → mongodb → rabbitmq → redis → exporters

Her adımdan sonra bir sonrakine geçmeden önce servisi doğrulamak istersen scripts/validate-advanced.sh scriptini de kullanabilirsin.

