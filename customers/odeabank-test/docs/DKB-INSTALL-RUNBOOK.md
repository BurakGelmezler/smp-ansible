# Dünya Katılım Bankası — Kurulum Runbook (Data Layer + API Gateway)

**Customer:** `dkb`
**Env:** `prod` (TEST ortamı sunucuları)
**Inventory:** `customers/odeabank-test/data.yml` + `customers/odeabank-test/apigateway.yml`

Bu doküman, Vault ayağa kalktıktan sonra sırayla kurulacak 5 bileşeni
(RabbitMQ, Redis, SeaweedFS, Spark, API Gateway/Nginx) kapsar. Çalıştırma
ortamı: OpenShift cluster içindeki **sre podu** — bu repo (`smp-ansible`)
sre poduna aktarılıp komutlar oradan çalıştırılır.

## Ön koşullar

- Vault (smp-helm `customers/dkb/values/vault.yaml`) deploy edilmiş ve
  unseal edilmiş olmalı — API Gateway adımı (`nginx_tls_use_vault_agent:
  true`) `vault.smp-secret.svc.cluster.local:8200`'e canlı erişim gerektiriyor.
- OpenShift'ten (sre pod'un çalıştığı network) aşağıdaki 5 sunucuya TCP 22
  (SSH) erişimi açık olmalı.
- SSH: `thor` kullanıcısı + SSH key (PEM) + NOPASSWD sudo — root+parola
  DEĞİL (bkz. `playbooks/vm-bootstrap.yml`, `PermitRootLogin no`).
  `customers/odeabank-test/group_vars/all/main.yml` → `ansible_ssh_private_key_file`
  şu an AWS provası key'ine (`~/.ssh/awstest-thor`) işaret ediyor — gerçek
  kurulum için yeni bir keypair (örn. `~/.ssh/dkb-thor`) üretilip bu satır
  güncellenmeli.
- `ansible-galaxy collection install -r requirements.yml` bir kere
  çalıştırılmış olmalı.

## Sunucu listesi (bu runbook'un kapsadığı 5 host)

| Bileşen | Inventory host | IP |
|---|---|---|
| RabbitMQ | `dkb-y-rbmq-01` | `10.165.20.64` |
| Redis | `dkb-y-rdis-01` | `10.165.20.68` |
| SeaweedFS | `dkb-y-swfs-01` | `10.165.20.72` |
| Spark | `dkb-y-sprk-01` | `10.165.20.69` |
| API Gateway (Nginx) | `dkb-y-apgw-01` | `172.19.120.79` |

(MongoDB — `dkb-y-mong-01` / `10.165.41.171` — inventory'de tanımlı ama bu
runbook'un kapsamında değil, ayrı çalıştırılabilir; bkz. adım 2 notu.)

## 0. Bağlantı testi (ping)

Kuruluma geçmeden önce 5 sunucuya erişimi doğrula:

```bash
ansible -i customers/odeabank-test/data.yml -i customers/odeabank-test/apigateway.yml \
  "rabbitmq:redis:seaweedfs:spark:apigateway" -m ping
```

Hepsi `SUCCESS` dönmeden sonraki adımlara geçme — port 22 kapalıysa veya
SSH key/kullanıcı hazır değilse burada hata alınır.

Hangi host'ların hangi playbook'a dahil olduğunu görmek istersen:

```bash
ansible-playbook -i customers/odeabank-test/data.yml playbooks/mq.yml --limit rabbitmq --list-hosts
```

## 1. RabbitMQ

```bash
ansible-playbook -i customers/odeabank-test/data.yml playbooks/mq.yml --limit rabbitmq
```

## 2. Redis

```bash
ansible-playbook -i customers/odeabank-test/data.yml playbooks/nosql.yml --limit redis
```

> Not: `nosql.yml` MongoDB'yi de kapsıyor (`mongodb` + `redis` grupları aynı
> kategori playbook'unda). `--limit redis` sadece Redis'i kurar. MongoDB'yi
> de bu arada kurmak istersen: `--limit mongodb,redis`.

## 3. SeaweedFS

```bash
ansible-playbook -i customers/odeabank-test/data.yml playbooks/storage.yml --limit seaweedfs
```

## 4. Spark

```bash
ansible-playbook -i customers/odeabank-test/data.yml playbooks/bigdata.yml --limit spark
```

## 5. API Gateway (Nginx)

```bash
ansible-playbook -i customers/odeabank-test/apigateway.yml playbooks/apigateway.yml --limit apigateway
```

> Vault ayakta değilse bu adım vault-agent sertifika render'ında takılır —
> adım 0'daki ön koşula bkz.

## Kurulumdan sonra doğrulama

```bash
ansible-playbook -i customers/odeabank-test/data.yml playbooks/exporters.yml \
  --limit rabbitmq:redis:seaweedfs:spark
```

`scripts/validate-basic.sh` de tek-instance-mode kontrolleri için
kullanılabilir (DKB `deployment_mode: basic`).

## Bu runbook kapsamı dışında kalan açık maddeler

- `dns_servers`, `yum_mirror_base`, `os_mirror_base`, Harbor URL/token,
  `smp_version` — `customers/odeabank-test/group_vars/all/main.yml` içinde hâlâ TODO.
- `nginx_upstreams` / `nginx_stream_proxies` / vhost `proxy_pass_dynamic`
  hedefleri — `TODO_CLUSTER_VIP` netleşmeden APGW gerçek trafiği cluster'a
  yönlendiremez (nginx yine de ayağa kalkar, `dynamic_resolve` sayesinde;
  gerçek VIP gelene kadar 502 döner).
- Disk mount noktaları (`/mnt/data/...` varsayımı) — `df -h` ile doğrulanmalı.
- MSSQL host bilgisi (`dkb-y-msql-01`) dolduruldu ama ansible bu sunucuyu
  KURMUYOR — sadece exporter/bağlantı config'i için; `mssql_exporter_user_db`
  hâlâ chart default'u `sa` (gerçek kullanıcı `smartmessagesqluser`, parola
  henüz verilmedi — `vault.yml`'e eklenmesi gerekiyor).
