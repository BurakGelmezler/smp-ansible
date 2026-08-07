# KKB (Kredi Kayıt Bürosu) — smp-ansible inventory

**İSKELET.** Müşteri erişimi/mimari bilgisi HENÜZ YOK — K8s mi VM mi, MSSQL mi
PostgreSQL mi, basic mi advanced mi olacağı netleşmedi. Bu dizin, diğer
müşterilerle (Zurich/DKB) aynı yapıyı taşımak için TODO_KKB_* placeholder'larla
oluşturuldu. Gerçek envanter/mimari bilgisi gelince doldurulacak.

## Yapı
- `group_vars/all/main.yml` — non-sensitive global config (env/customer/mode, TLS, domain TODO)
- `group_vars/all/vault.yml` — ansible-vault ile şifrelenecek secret placeholder'ları
- `group_vars/all/zz-vault-runtime.yml` — Vault KV runtime lookup'ları (Vault deploy edilene kadar TAMAMEN yorumda)
- `data.yml` — data-layer inventory (TÜM host'lar TODO_KKB_*, basic-mode varsayımıyla)
- `apigateway.yml` — Nginx APGW inventory (TODO_KKB_*)
- `k8s.yml` — K8s inventory — **VARSAYIM**, müşterinin kendi cluster'ı mı yoksa
  RKE2 mi kuracağımız belirsiz; netleşene kadar REFERENCE ONLY (manage_kubernetes: false)

## Açık Maddeler (İLK ÖNCELİK — mimari netleşmeden kurulum planlanamaz)

- [ ] K8s: müşteri kendi cluster'ını (OpenShift/RKE2/başka) mı verecek, yoksa
      SmartMessage RKE2 mi kuracak? (manage_kubernetes flag'i buna göre değişir)
- [ ] Data katmanı: MSSQL mi PostgreSQL mi, harici mi SmartMessage mi kuracak?
- [ ] Deployment mode: basic (tek node) mi advanced (HA) mi?
- [ ] Airgap mi, internet erişimi var mı? (Harbor/GHCR mirror kararı buna bağlı)
- [ ] Müşteri domain'i, VPN/erişim zinciri

Yukarıdakiler netleşmeden `data.yml`/`k8s.yml`/`apigateway.yml`'deki
TODO_KKB_* değerleri anlamlı şekilde doldurulamaz — bu dosyalar şu an sadece
yapı iskeleti.
