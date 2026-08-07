# Dünya Katılım Bankası (DKB) — Technical Operator Access

**Status:** İSKELET — müşteri erişimi henüz VERİLMEDİ (2026-07-30, "daha bağlanmadık").
**Customer:** `dunyakatilim` (code `DKB`) · **Env:** test (prod sonra)
**K8s:** OpenShift (müşteri-kurulu) · **Mode:** basic (single-node data layer)

> ⚠ **Bu müşteri farklı.** Cluster müşterinin OpenShift kurulumu. Erişim **cluster
> İÇİNDEN** (`smp-sre` chart'ının pod'u) yapılır — dışarıdan SSH/kubeconfig YOK
> (TR Sigorta'daki Delinea PAM akışından farklı). OpenShift API endpoint / VIP
> henüz dokümante değil.

---

## 0. Erişim zinciri (TODO — müşteri erişim verince doldur)

```
1) VPN          TODO_DKB_VPN            (müşteri sağlar — FortiClient? IPsec?)
2) oc login     TODO_DKB_OPENSHIFT_API  (oc login -u <user> https://<api>:6443)
                — VEYA — sre pod: oc -n smp-sre exec -it <sre-pod> -- bash
3) oc/kubectl   cluster içinden. ArgoCD ns = smp-delivery (TR Sigorta deseni).
```

### PAM/secret (varsa)
- TODO_DKB: müşteri PAM/atlama sunucusu kullanıyorsa buraya yaz (TR Sigorta
  `TRS-ACCESS.md` formatı). Parola PLAINTEXT YAZILMAZ.

---

## 1. Bekleyen bootstrap (erişim gelince sırayla)

1. **ArgoCD root app'i uygula** (smp-helm `customers/dunyakatilim/` HAZIR, pin=2.15.9):
   ```
   oc apply -f <smp-helm>/customers/dunyakatilim/smp-delivery/smp-delivery.yaml
   ```
   (source path: `customers/dunyakatilim/smp-delivery`, dest `kubernetes.default.svc`)
2. **`TODO_DKB_*` değerlerini doldur** — hem burada (inventory) hem smp-helm
   `customers/dunyakatilim-test/`'de:
   - `TODO_DKB_DOMAIN` → `smp-{api,app,r,cdn}-test.dunyakatilim.com.tr`
   - `TODO_DKB_OPENSHIFT_API`, `TODO_DKB_INTERNAL_SUBNET`, `TODO_DKB_VPN_EGRESS_IP`
   - `TODO_DKB_ES_HOST/PORT/USER`, `TODO_DKB_VAULT_ROOT_TOKEN_BASE64`, `TODO_DKB_SLACK_WEBHOOK_URL`
   - `TODO_DKB_HARBOR_ROBOT_USER`, `TODO_DKB_MONGO_ADMIN_USER`
   - data.yml: `TODO_DKB_MONGO_IP`, `TODO_DKB_REDIS_IP` (+ RMQ 10.165.20.64 doğrula)
3. **vault.yml oluştur** (ansible-vault ile şifreli) — `group_vars/all/vault.yml`;
   `main.yml`'in referansladığı `vault_*` değişkenleri.
