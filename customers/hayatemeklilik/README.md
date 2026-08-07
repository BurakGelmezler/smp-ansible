# Hayat Emeklilik — smp-ansible inventory

**İSKELET, PROD-only.** Tek ortam kurulacak: PROD (ayrı bir TEST kurulumu
YOK). Sunucular **RHEL 9.x** — vendor RPM/GHCR mirror pipeline'ı standart
(Rocky/RHEL), AlternatifBank'ın Ubuntu/.deb özel durumu geçerli değil.
Deployment mode: **advanced/HA** (3-node MongoDB ReplicaSet + RabbitMQ
Cluster + Redis Sentinel + 2-node keepalived APGW — Zurich pattern).
K8s modeli ve SQL teknolojisi (MSSQL/PostgreSQL) HÂLÂ netleşmedi — bkz.
Açık Maddeler. Gerçek envanter/IP bilgisi gelince TODO_HEM_* placeholder'ları
doldurulacak.

## Yapı
- `group_vars/all/main.yml` — non-sensitive global config (env: prod, deployment_mode: advanced, TLS, domain TODO)
- `group_vars/all/vault.yml` — ansible-vault ile şifrelenecek secret placeholder'ları
- `group_vars/all/zz-vault-runtime.yml` — Vault KV runtime lookup'ları (Vault deploy edilene kadar TAMAMEN yorumda)
- `data.yml` — data-layer inventory (3-node HA gruplar, host'lar TODO_HEM_*)
- `apigateway.yml` — Nginx APGW inventory (2-node keepalived, TODO_HEM_*)
- `k8s.yml` — K8s inventory — **VARSAYIM**, müşterinin kendi cluster'ı mı yoksa
  RKE2 mi kuracağımız belirsiz; netleşene kadar REFERENCE ONLY (manage_kubernetes: false)

## Açık Maddeler (İLK ÖNCELİK — mimari netleşmeden kurulum planlanamaz)

- [ ] K8s: müşteri kendi cluster'ını (OpenShift/RKE2/başka) mı verecek, yoksa
      SmartMessage RKE2 mi kuracak? (manage_kubernetes flag'i buna göre değişir)
- [ ] Data katmanı: MSSQL mi PostgreSQL mi, harici mi SmartMessage mi kuracak?
- [ ] Airgap mi, internet erişimi var mı? (Harbor/GHCR mirror kararı buna bağlı)
- [ ] Müşteri domain'i, VPN/erişim zinciri

~~Deployment mode: basic mi advanced mi?~~ — **ÇÖZÜLDÜ: advanced/HA, RHEL 9.x.**

Yukarıdakiler netleşmeden `data.yml`/`k8s.yml`/`apigateway.yml`'deki
TODO_HEM_* değerleri anlamlı şekilde doldurulamaz — bu dosyalar şu an sadece
yapı iskeleti.
