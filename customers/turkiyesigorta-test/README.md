# Türkiye Sigorta (MIP) — TEST/UAT Data Layer

TEK-NODE test veri katmanı (`deployment_mode: basic`). **PROD ayrı klasördür**
(`customers/turkiyesigorta` — 172.18.248.x, 3-node HA); bu envanter yalnız test
içindir ve IP set'i tamamen farklıdır (172.17.53.x) → yanlışlıkla prod'a
koşulamaz.

## Topoloji (tek-node)

| Servis | Host (real) | IP | Mevcut → Hedef |
|--------|-------------|----|----|
| Redis | L1-MIPRDS01-t | 172.17.53.23 | 7.2.8 → **8.8.0** |
| RabbitMQ | L1-MIPRBTMQ01-t | 172.17.53.22 | 4.1.x → **4.3.2** (erlang 27.3.4.13) |
| MongoDB | L1-MIPMNGDB01-t | 172.17.53.24 | → **8.0** |

MSSQL harici/müşteri-yönetimli (grup yok → rol koşmaz). PostgreSQL/etcd/seaweedfs
yok. K8s müşteri-ownlı.

## Erişim / çalıştırma

Ansible **controller = L1-MIPSRE01-t** (PAM secret 791). ghcr/github egress
SRE'de var, data VM'lerinde yok → artifact pull controller'da yapılır.
SRE→data VM passwordless SSH key kuruldu (2026-07-16, `~/.ssh/id_ed25519`).

```bash
# SRE üzerinde:
ansible -i customers/turkiyesigorta-test/data.yml all -m ping
ansible-playbook -i customers/turkiyesigorta-test/data.yml playbooks/nosql.yml  # mongo+redis
ansible-playbook -i customers/turkiyesigorta-test/data.yml playbooks/mq.yml     # rabbitmq
```

## Ön koşullar (upgrade öncesi)

1. `group_vars/all/vault.yml` (ansible-vault) — `vault_artifact_registry_password`
   (GitHub PAT `read:packages`) + mevcut data-layer parolaları (redis/rabbit/mongo,
   **korunmalı** — kurulu ortam, yeni parola üretme kapalı).
2. **YEDEK**: Redis RDB/AOF · RabbitMQ definitions export · MongoDB dump.
3. Servis servis upgrade + doğrulama (SMP test pod'ları yeniden bağlanıyor mu).

> ⚠️ Test veri katmanı paylaşımlı (SMP test pod'ları + hotfix scheduler) →
> her upgrade'de kısa restart kesintisi olur.
