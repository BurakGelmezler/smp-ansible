# Migros — SMP 2.14.6 (Azure AKS)

Migros, SmartMessage'ın **Azure AKS (managed)** müşterisi. SMP 2.14.6 canlı çalışıyor
(eski 2.12.4 silindi). Bu klasör Migros'a özel **ansible** config'idir.

## ⚠ Kapsam (önemli)

Migros'ta data-layer **müşteri-yönetimli mevcut sunucular** (kurulu):

| Servis | VM IP | Sürüm |
|--------|-------|-------|
| Redis (Sentinel, mymaster) | 10.34.9.203–205 | 7.2.3 |
| RabbitMQ (cluster, vhost smartmessage) | 10.34.9.200–202 | 4.1.0 / Erlang 27.3.3 |
| MongoDB (RS migroscluster) | 10.34.9.206–208 | 8.0.12-4 |
| Oracle (RAC, SERVICE_NAME=SMS) | 10.34.85.31–33 (`dbosmartmessage01.migros.local`) | 19.26.0.0.0 |
| nginx API Gateway (Azure private, MIAZRSMP01/02) | 10.33.44.10–11 | — |

> Not: HAProxy = in-cluster POD (smp-ingress ns), data-layer VM değil. App'ler Rabbit/Redis/Mongo'ya direkt bağlanır. smp-sre de POD.

Bu yüzden ansible **data-layer'ı KURMAZ**. `site.yml` / `sql.yml` / `nosql.yml` /
`mq.yml` **ÇALIŞTIRMA** — kurulu servisi yeniden kurar (tehlikeli). K8s = AKS
managed (RKE2 değil) → `kubernetes.yml` / `k8s.yml` **YOK**.

## Çalıştırılacak playbook'lar (SSH açıldıktan sonra)

```bash
# 1) vault-agent cert injection (data-layer VM'leri + nginx → AKS Vault 8200)
ansible-playbook -i customers/migros/data.yml       playbooks/vault-certificates.yml
# 2) API Gateway (nginx; HA = Azure Standard LB, keepalived YOK)
ansible-playbook -i customers/migros/apigateway.yml playbooks/apigateway.yml
# 3) Müşteri dökümanları (md üretimi)
ansible-playbook -i customers/migros/data.yml       playbooks/docs.yml
# bağlantı testi
ansible -i customers/migros/data.yml all -m ping
```

## Açık bağımlılıklar (Migros — erişim talep maili gönderildi)

- **SSH 22**: SRE (10.34.9.211) + AKS worker + VPN → data-layer VM'leri (10.34.9.200-208) + nginx (Azure 10.33.44.10/11). Açılınca `group_vars/all/main.yml` ve inventory'deki `ansible_user`/key doldurulacak. *(03-07: nginx VM'leri kuruldu, SSH açılması bekleniyor.)*
- **Vault PKI 8200**: data-layer VM'leri + nginx → AKS Vault (10.33.45.0/24).
- **API Gateway HA**: nginx Azure'da (10.33.44.10/11) → **Azure Standard LB** (keepalived YOK; Azure VRRP bloklu). LB frontend public IP = DNS hedefi. Bkz. `docs/MIG-NGINX-AZURE-HA.md`.
- **DNS A**: `smp-{api,app,r,cdn}.migrosduyuru.com` → Azure LB frontend.
- **Wildcard SSL**: `*.migrosduyuru.com`.
- **Yeni sunucu**: SeaweedFS + Spark (biz kuracağız).
- **Eski tanım sil**: `ileti.migros.com.tr`, `sme.migrosduyuru.com`.

## Secrets

HashiCorp Vault (AKS `smp-secret` ns, HA Raft 3-node). Canonical KV:
`smp/data_layer/{sql_default,sql_replica,sql_common_default,sql_common_replica,mongo_default,redis_default,rabbit_default}`.
PKI: `pki` + `pki_int` (roller kestrel-app/identity-signing/smtp-app + data-*).

> Helm (uygulama) tarafı: `smp-helm/customers/migros/`. Bu repo yalnız VM-seviyesi
> (vault-agent + nginx) + dökümanları yönetir.
