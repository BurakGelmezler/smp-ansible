# 09 — ArgoCD Bootstrap + Helm Release Adoption

> PROD MTA cluster'da 5 helm release `helm-direct` kurulu. ArgoCD bootstrap
> edildikten sonra her release ApplicationSet ile yönetilebilir hale gelecek.
> Bu doc adoption sırasını + drift kontrol prosedürünü tanımlar.

## Mevcut state (2026-05-12)

| Release | Namespace | Chart | Live values boyut |
|---------|-----------|-------|---------------------|
| `smp-mta` | smp-mta | smp-mta-1.1.0 | 76 satır |
| `elastic-operator` | smp-observability | eck-operator-3.3.2 | 8 satır |
| `kube-prometheus` | smp-observability | kube-prometheus-stack-82.17.0 | 54 satır |
| `jaeger` | smp-observability | jaeger-4.6.0 | 114 satır |
| `otel-collector` | smp-observability | opentelemetry-collector-0.147.1 | 123 satır |
| (+ rke2-* in kube-system — RKE2 helm controller managed, NOT adoption scope) | | | |

ArgoCD: **kurulu değil.** Open task.

## ApplicationSet'ler (smp-helm/customers/prod-mta/smp-delivery/)

| Application | values dosyaları | automated sync |
|-------------|-------------------|----------------|
| `smp-delivery` (app-of-apps) | — | ⛔ disabled |
| `smp-mta` | `smp-mta/values.yaml` + `customers/prod-mta/values/smp-mta.yaml` | ⛔ disabled |
| `elastic-operator` | `elastic-operator/values.yaml` + `customers/prod-mta/values/elastic-operator.yaml` | ⛔ disabled |
| `kube-prometheus` | `kube-prometheus/values.yaml` + `smp-observability/values-kube-prometheus-prod-mta.yaml` + `customers/prod-mta/values/kube-prometheus.yaml` | ⛔ disabled |
| `jaeger` | `jaeger/values.yaml` + `smp-observability/values-jaeger.yaml` + `customers/prod-mta/values/jaeger.yaml` | ⛔ disabled |
| `otel-collector` | `otel-collector/values.yaml` + `customers/prod-mta/values/otel-collector.yaml` | ⛔ disabled |

**Hepsi `automated sync KAPALI`** — drift olursa silent overwrite olmasın.

## Adoption planı (sırayla)

### §A — ArgoCD kurulumu (PROD MTA cluster'a)
```bash
export KUBECONFIG=~/.kube/prod-mta-config

# 1. ArgoCD namespace
kubectl create ns argocd

# 2. ArgoCD install (latest stable)
helm repo add argo https://argoproj.github.io/argo-helm
helm install argocd argo/argo-cd -n argocd \
  --set global.image.repository=ghcr.io/smartmessage/argocd \
  --set server.service.type=NodePort \
  --set server.service.nodePortHttp=31080

# 3. Admin password al
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

### §B — Repo + namespace setup
```bash
# smp-delivery namespace (ApplicationSet'ler buraya gider)
kubectl create ns smp-delivery

# argocd-repo: GitHub PR'la oluştur, GitHub repo secret apply
# (smp-helm + customers/prod-mta için PAT bilgisi)
kubectl -n argocd apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: smp-helm-repo
  namespace: argocd
  labels:
    argocd.argoproj.io/secret-type: repository
stringData:
  url: https://github.com/smartmessage/smp-helm.git
  username: <github-user>
  password: <github-pat-classic-read>
EOF
```

### §C — Adoption: sırayla her release
**Sıra:** elastic-operator → kube-prometheus → jaeger → otel-collector → smp-mta
(MTA en sonda çünkü en kritik workload)

#### Per-release adoption (örnek: `smp-mta`)
```bash
# 1. Live values'ı bir kez daha dump'la (referans, comparison için)
helm -n smp-mta get values smp-mta -o yaml > /tmp/live-smp-mta.yaml

# 2. ApplicationSet'i apply et
kubectl apply -f \
  smp-helm/customers/prod-mta/smp-delivery/smp-mta.yaml

# 3. ArgoCD UI'da Application "OutOfSync" görünmemeli — eğer öyleyse:
argocd app diff smp-mta
# Drift olan değerleri customer values dosyasına aktar, commit + push, refresh
git diff smp-helm/customers/prod-mta/values/smp-mta.yaml

# 4. Diff = 0 olunca manuel sync (UI'dan veya CLI):
argocd app sync smp-mta --prune=false

# 5. Sync sonrası verify
argocd app get smp-mta
kubectl -n smp-mta get pods   # restart count delta = 0 olmalı
```

### §D — Drift fix sırası (her release için)

Drift bulunduğunda hangi katmana yazılacağına karar verme:

```
Live state diff'i      →  Hangi values dosyasına?
──────────────────────────────────────────────────
Tüm cluster'larda aynı  →  chart/values.yaml (chart upgrade)
Sadece PROD MTA için   →  customers/prod-mta/values/<rel>.yaml
Bu env türünde ortak   →  smp-observability/values-<rel>-prod-mta.yaml
```

### §E — Automated sync'e geçiş (uzun-vade)

Adoption tamamlandıktan + 1 hafta gözlem sonrası:

1. **smp-delivery (app-of-apps) önce:**
   ```yaml
   syncPolicy:
     automated:
       prune: false      # smp-delivery için prune YANLIŞ
       selfHeal: true
   ```

2. **Sonra her child application (sırayla, 1 günde 1):**
   ```yaml
   syncPolicy:
     automated:
       prune: false      # PVC + state korunsun
       selfHeal: true
   ```

3. **`smp-mta` için en sona bırak** — en kritik workload, en uzun gözlem süresi.

## Drift Snapshot (2026-05-12)

Live state ile chart hedef arasında bilinen drift'ler. ArgoCD adoption SONRASI
ayrı PR'larda fixlenecek:

### `smp-mta` migration (en büyük drift)

| Field | Live | Hedef | Migration etki |
|-------|------|-------|----------------|
| `mta.hostname` | `dev-mta.aka.sm` | `mta.aka.sm` | EHLO domain, deliverability ⚠️ |
| `mta.image` | `ghcr.io/kumocorp/kumomta` | `ghcr.io/smartmessage/kumomta` (chart pin) | Tüm DaemonSet restart |
| `mta.imageTag` | `latest` | `2026.03.04-bb93ecb1` (chart pin) | (image değişikliği ile birlikte) |
| `management.image.repository` | `registry.gitlab.com/.../smp-mta-management` | `ghcr.io/smartmessage/smp-mta-management-api` | mgmt pod restart |
| `management.image.tag` | `dev-ab9da843` | `dev-latest` | (image değişikliği ile birlikte) |
| `management.image.pullSecret` | `gitlab-registry` | `github-imagepull` (2026-05-11 eklendi) | (image değişikliği ile birlikte) |
| `management.environment` | `Development` | `Production` | env var change |
| `management.replicas` | 1 | 2 | HA, yeni pod scale |
| `monitoring.release` | `kube-exporters` | `kube-prometheus` | PodMonitor label, scrape configs |
| `tsa.replicas` | 2 | 5 | Throughput, 3 yeni TSA pod |
| `dragonfly.imageTag` | `latest` | `v1.38.0` (DEV pin) | Dragonfly pod restart |

**Migration sırası (operatör tetikler):**
1. mgmt image migration (gitlab → ghcr) — düşük risk, secret hazır
2. environment → Production, replicas → 2 — orta risk (mgmt pod scale)
3. monitoring.release → kube-prometheus + PodMonitor label fix — düşük risk
4. tsa.replicas → 5 — düşük risk (sadece scale up)
5. mta.image → chart pin — orta risk (DaemonSet rolling restart, in-flight mail kuyrukta kalır)
6. dragonfly.imageTag pin — orta risk (Dragonfly pod restart, state PV'de duruyor)
7. mta.hostname → mta.aka.sm — **YÜKSEK RİSK** (deliverability, kademeli planla)

### Diğer release'ler

- `elastic-operator`: live 8 satır, chart default ile yakın. Drift ihmal edilebilir.
- `kube-prometheus`: live grafana adminPassword + retention 15d + storage 20Gi. Customer values'da var.
- `jaeger`: live'da OTel v2 modern config (uiconfig + userconfig). Customer values'da snapshot.
- `otel-collector`: live tag 0.148.0 (chart default 0.147.0). Bunu chart upgrade ile bump.

## Rollback procedure

Eğer ArgoCD sync sonrası drift fark edilirse:

```bash
# 1. Application'ı pause et
argocd app set <name> --sync-policy none

# 2. Helm release'i live state'e revert et (revision history'den)
helm -n <ns> rollback <release> <prev-revision>

# 3. Live state'i yeniden dump'la
helm -n <ns> get values <release> -o yaml > /tmp/post-rollback.yaml

# 4. customer values dosyalarını bu state'e güncelle, push, refresh
# 5. argocd app diff <name> → 0 olduğunu doğrula
# 6. Application'ı yeniden enable et (manual sync, automated KAPALI)
```

## Önemli notlar

1. **Otomatik sync hiçbir koşulda live state'e bozulma izni vermez** — manuel sync sırasında bile `ServerSideApply=true` flag ile field manager mutate edilmez.
2. **Helm release revision history korunur** — ArgoCD ile değişmez, `helm history <release>` ile her zaman erişilebilir.
3. **PVC ve Secret data ignoreDifferences ile preserve edilir** — adoption sırasında Grafana password, ES password, MTA Dragonfly PV içeriği etkilenmez.
4. **smp-delivery namespace yok ise app-of-apps başarısız olur** — §B'de oluşturulur.
5. **Failed `sre` release** (live'da var, smp-sre namespace) — adoption scope DIŞI, ayrı bir iş.
