# AnadoluBank — smp-ansible inventory

**İSKELET, TEST.** Müşteri **OpenShift** (kendi kurulumu, hem TEST hem PROD'da
mevcut) — RKE2/kubernetes.yml BU MÜŞTERİ İÇİN KULLANILMAZ, `k8s.yml` bilerek
YOK. Data katmanı (Mongo/RabbitMQ/Redis + SeaweedFS/Spark) yine de ayrı
VM'lere kuruluyor (Zurich/DKB pattern — K8s'in varlığı data katmanının
VM-tabanlı olmasını engellemiyor). Basic mode: tek node, HA yok — bu ortamın
PROD karşılığı `customers/anadolubank/` (advanced/HA).

SQL teknolojisi (MSSQL/PostgreSQL) HENÜZ netleşmedi — bkz. Açık Maddeler.
Gerçek IP/erişim bilgisi gelince TODO_ANB_* placeholder'ları doldurulacak.

## Yapı
- `group_vars/all/main.yml` — non-sensitive global config (env: test, deployment_mode: basic)
- `group_vars/all/vault.yml` — ansible-vault ile şifrelenecek secret placeholder'ları
- `group_vars/all/zz-vault-runtime.yml` — Vault KV runtime lookup'ları (Vault deploy edilene kadar TAMAMEN yorumda)
- `data.yml` — data-layer inventory (tek node, host'lar TODO_ANB_*)
- `apigateway.yml` — Nginx APGW inventory (tek node, TODO_ANB_*)
- `k8s.yml` — **YOK (kasıtlı)** — OpenShift müşteri tarafından kurulu

## Açık Maddeler (kurulum öncesi netleşmeli)

- [ ] Data katmanı SQL teknolojisi (MSSQL/PostgreSQL/yok)
- [ ] Airgap durumu (Harbor mı GHCR mı)
- [ ] Müşteri erişimi + domain + VPN
- [ ] SMP versiyonu (smp_version)
- [ ] OpenShift API endpoint / erişim zinciri (sre-podu-içeriden mi?)
