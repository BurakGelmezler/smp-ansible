# Dünya Katılım Bankası (DKB) — smp-ansible inventory

**İSKELET (2026-07-30).** Müşteri **OpenShift** (kendi kurulumu); **basic mode**
(single-node data layer). Müşteri erişimi + gerçek değerler gelince `TODO_DKB_*`
yerleri doldurulacak; şu an bağlanılmadı.

## Yapı
- `group_vars/all/main.yml` — non-sensitive global config (env/customer/mode, Harbor, single-node flags, TLS, domain TODO)
- `group_vars/all/vault.yml` — **HENÜZ YOK** — ansible-vault ile şifreli secret'lar (erişim gelince oluştur: `vault_artifact_registry_password`, `vault_smp_rmq_smartmessage_password`, …)
- `data.yml` — data-layer inventory (mongo/redis/rabbit **tek node**; MSSQL harici referans)
- `k8s.yml` — OpenShift **REFERENCE ONLY** (`manage_kubernetes: false`, playbook koşulmaz)
- `docs/DKB-ACCESS.md` — erişim reçetesi iskeleti + bootstrap adımları
- `docs/DKB-VM-INVENTORY.md` — VM envanteri iskeleti (bilinen + TODO IP'ler)

## İkiz repo
smp-helm karşılığı: **`customers/dunyakatilim/`** (Helm values + ArgoCD app-of-apps,
pin `2.15.9`, root app hazır). Buradaki `TODO_DKB_*` ile o taraftaki `TODO_DKB_*`'i
**SENKRON** tut — değişiklikte ikisini de güncelle.

## Sıradaki (müşteri erişimi gelince)
1. `docs/DKB-ACCESS.md`'deki erişim zincirini doldur (VPN + oc login / sre pod)
2. `TODO_DKB_*` değerlerini iki repoda da doldur, `vault.yml` oluştur
3. ArgoCD root app'i uygula (`oc apply -f <smp-helm>/customers/dunyakatilim/smp-delivery/smp-delivery.yaml`)
4. data-layer + exporter playbook'larını çalıştır

## TODO_DKB_* senkron (smp-helm ↔ smp-ansible)

Onboarding placeholder'ları iki repoda **token-for-token** aynı. Değer gelince
tek isimle iki tarafta da doldur.

**Ortak (ikisinde de aynı token):** `TODO_DKB_DOMAIN`, `TODO_DKB_DOMAIN_INTERNAL`,
`TODO_DKB_ES_HOST/PORT/USER`, `TODO_DKB_INTERNAL_SUBNET`, `TODO_DKB_VPN_EGRESS_IP`,
`TODO_DKB_SLACK_WEBHOOK_URL`, `TODO_DKB_VAULT_ROOT_TOKEN_BASE64`,
`TODO_DKB_MONGO_IP`, `TODO_DKB_REDIS_IP`, `TODO_DKB_RMQ_IP`, `TODO_DKB_OPENSHIFT_API`.

**Sadece smp-helm** (chart/infra değerleri): `TODO_DKB_APGW_IP_1`,
`TODO_DKB_CLUSTER_VIP`, `TODO_DKB_SPARK_IP`, `TODO_DKB_SWFS_IP`,
`TODO_DKB_GRAFANA_ADMIN_PASSWORD`, `TODO_DKB_HAPROXY_STATS_PASSWORD`,
`TODO_DKB_RANCHER_BOOTSTRAP_PASSWORD` (parolalar burada `group_vars/all/vault.yml`'e girer).

**Sadece smp-ansible** (provisioning/erişim): `TODO_DKB_HARBOR_ROBOT_USER`,
`TODO_DKB_MONGO_ADMIN_USER`, `TODO_DKB_VPN`.
