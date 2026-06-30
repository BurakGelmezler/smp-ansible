# Migros — SMP 2.14.6 (Azure AKS)

Migros, SmartMessage'ın **Azure AKS (managed)** müşterisi. SMP **2.14.6 CANLI** çalışıyor
(eski 2.12.4 silindi); login ÇALIŞIYOR, admin hesabında 19 modülün tümü açık. Cluster =
`aks-smart-message-prod-001` (pod net 10.244.x; internal ingress LB **10.33.45.11**;
worker IP'leri 10.33.45.7/9/10/12). Public hostname'ler:
`smp-{api,app,r,cdn}.migrosduyuru.com`. Bu klasör Migros'a özel **ansible** config'idir.

## ⚠ Kapsam (önemli)

Migros'ta data-layer **müşteri-yönetimli mevcut sunucular** (on-prem, kurulu) — SMP KURMAZ
(app'ler wire-uyumlu):

| Servis | VM IP | Sürüm |
|--------|-------|-------|
| Redis (Sentinel, mymaster) | 10.34.9.203–205 | 8.8.0 |
| RabbitMQ (cluster, vhost smartmessage) | 10.34.9.200–202 | 4.3.2 + Khepri / Erlang 27.3.3 |
| MongoDB (RS migroscluster) | 10.34.9.206–208 | 8.0.12-4 |
| Oracle (RAC, SERVICE_NAME=SMS) | 10.34.85.31–33 (`dbosmartmessage01.migros.local`) | 19.26.0.0.0 |
| nginx API Gateway | **[BEKLEMEDE / TBD]** — Azure'a taşınıyor | — |

> ⚠ **nginx API Gateway Azure'a taşınıyor**: Migros yeni Azure VM'leri sağlayacak, nginx
> yeniden kurulacak (on-prem DMZ .185/.186 prototipi terk edildi). VM IP/host = **Azure'dan
> sağlanacak — TBD**. keepalived/VRRP Azure'da ÇALIŞMAZ (gratuitous-ARP/L2 bloklu) → HA =
> **Azure Standard Load Balancer (L4 passthrough)**, keepalived DEĞİL.

> Not: HAProxy = in-cluster POD (smp-ingress ns), data-layer VM değil. App'ler Rabbit/Redis/Mongo'ya direkt bağlanır. smp-sre de POD.

Bu yüzden ansible **data-layer'ı KURMAZ**. `site.yml` / `sql.yml` / `nosql.yml` /
`mq.yml` **ÇALIŞTIRMA** — kurulu servisi yeniden kurar (tehlikeli). K8s = AKS
managed (RKE2 değil) → `kubernetes.yml` / `k8s.yml` **YOK**.

## Çalıştırılacak playbook'lar (SSH açıldıktan sonra)

```bash
# 1) vault-agent cert injection (data-layer VM'leri + nginx → AKS Vault NodePort 30820)
ansible-playbook -i customers/migros/data.yml       playbooks/vault-certificates.yml
# 2) API Gateway (nginx) — Azure'da: Azure Standard LB (L4); keepalived YOK
ansible-playbook -i customers/migros/apigateway.yml playbooks/apigateway.yml
# 3) Müşteri dökümanları (md üretimi)
ansible-playbook -i customers/migros/data.yml       playbooks/docs.yml
# bağlantı testi
ansible -i customers/migros/data.yml all -m ping
```

## Açık bağımlılıklar / BEKLEMEDE (Migros — erişim talep maili gönderildi)

- **[BEKLEMEDE / TBD] nginx API Gateway → Azure**: Migros yeni Azure VM'leri sağlayacak; VM IP/host **Azure'dan gelecek**. HA = **Azure Standard LB (L4 passthrough)**, keepalived DEĞİL (Azure'da çalışmaz).
- **[BEKLEMEDE] SeaweedFS (object storage / S3)**: henüz kurulmadı (cluster içinde, SMP kurar).
- **[BEKLEMEDE] Spark (datapipelines)**: sonra gelecek (cluster içinde, SMP kurar).
- **SSH 22**: AKS worker + VPN → data-layer VM'leri (10.34.9.200-208) + nginx (Azure VM'leri — TBD). Açılınca `group_vars/all/main.yml` ve inventory'deki `ansible_user`/key doldurulacak.
- **Vault NodePort 30820** (8200 DEĞİL): data-layer VM'leri + nginx → AKS Vault.
- **DNS A**: `smp-{api,app,r,cdn}.migrosduyuru.com` → nginx API Gateway (Azure LB VIP — TBD). Gerçek DNS yokken test: AKS CoreDNS-custom + client `/etc/hosts` → `10.33.45.11`.
- **Wildcard SSL**: `*.migrosduyuru.com` (müşteri sağlar; nginx'te TLS terminasyonu).
- **AWS KMS**: Vault auto-unseal için AWS KMS endpoint'e egress (cluster → kms.<region>.amazonaws.com:443).
- **Eski tanım sil**: `ileti.migros.com.tr`, `sme.migrosduyuru.com` (eski LB VIP .230).

## Secrets

HashiCorp Vault (AKS `smp-secret` ns, HA Raft 3-node). Canonical KV:
`smp/data_layer/{sql_default,sql_replica,sql_common_default,sql_common_replica,mongo_default,redis_default,rabbit_default}`.
PKI: `pki` + `pki_int` (roller kestrel-app/identity-signing/smtp-app + data-*).

> Helm (uygulama) tarafı: `smp-helm/customers/migros/`. Bu repo yalnız VM-seviyesi
> (vault-agent + nginx) + dökümanları yönetir.
