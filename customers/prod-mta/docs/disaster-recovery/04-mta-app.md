# 04 — MTA App Deployment (smp-mta + smp-observability)

> Live helm release: `smp-mta` in namespace `smp-mta`. Bileşenler: smpmta DaemonSet
> (kumomta), TSA (StatefulSet, 2 replica), Dragonfly (Deployment + local PV),
> management console (Deployment), ECK Elasticsearch (smp-observability).

## Helm chart

| Bilgi | Değer |
|-------|-------|
| Chart | `smp-helm/smp-mta` |
| Release name | `smp-mta` (namespace `smp-mta` ile aynı) |
| Values | `smp-helm/customers/prod-mta/values/smp-mta.yaml` (canonical, single source) |
| Image (kumomta — chart default) | `ghcr.io/smartmessage/kumomta:2026.03.04-bb93ecb1` (chart pin'i — `ghcr.io/kumocorp/kumomta` upstream'den mirror) |
| Image (management — chart hedef) | `ghcr.io/smartmessage/smp-mta-management-api:dev-latest` (GitHub Container Registry, DEV ile aynı) |
| Image (management — live şu an) | `registry.gitlab.com/.../smp-mta-management:dev-ab9da843` ⚠️ helm upgrade ile ghcr'ye geçer |
| Pull secret (chart hedef) | `github-imagepull` (smp-mta ns) |
| Pull secret (live şu an) | `gitlab-registry` ⚠️ helm upgrade öncesi `github-imagepull` kopyalanmalı |

## Komple deployment sırası

```bash
export KUBECONFIG=~/.kube/prod-mta-config

# 1. Namespace
kubectl create ns smp-mta
kubectl create ns smp-observability

# 2. Worker label (smp-mta DaemonSet için)
for n in prd-x-kubw-01 prd-x-kubw-02 prd-x-kubw-03 prd-x-kubw-04 prd-x-kubw-05; do
  kubectl label node $n role=mta --overwrite
done

# 3. Local PVs oluştur (host disk üzerinde dizinler önceden hazır olmalı)
# Bak: "Local PV'ler" bölümü aşağıda

# 4. Image pull secret (GitHub Container Registry)
# Tavsiye: DEV'den kopyala (aynı GHCR PAT, GitLab → GitHub migrasyonu sonrası):
kubectl --kubeconfig ~/.kube/dev-config -n smp-mta get secret github-imagepull -o yaml \
  | kubectl --kubeconfig ~/.kube/prod-mta-config -n smp-mta apply -f -

# Veya sıfırdan oluştur:
# kubectl -n smp-mta create secret docker-registry github-imagepull \
#   --docker-server=ghcr.io \
#   --docker-username=<github-user> \
#   --docker-password=<github-pat>  # classic PAT with read:packages

# 5. DKIM keys
# Bak: "DKIM keys" bölümü aşağıda

# 6. ECK operator + Elasticsearch + Kibana
# Bak: "Observability" bölümü aşağıda

# 7. smp-mta helm install
cd smp-helm
helm upgrade --install smp-mta ./smp-mta \
  --namespace smp-mta \
  --values smp-mta/values.yaml \
  --values customers/prod-mta/values/smp-mta.yaml

# 8. Doğrulama
kubectl -n smp-mta get pods
# smpmta-XXXXX (DaemonSet, 5 pod, hostNetwork)
# smpmta-tsa-0, smpmta-tsa-1 (StatefulSet)
# dragonfly-XXXXX (Deployment, 1 pod)
# smp-mta-management-XXXXX (Deployment, 1 pod)
```

## Cluster mevcut helm values (live state, 2026-05-11)

```yaml
mta:
  enabled: true
  hostname: dev-mta.aka.sm     # ⚠️ PROD'da 'mta.aka.sm' olmalı
  image: ghcr.io/kumocorp/kumomta
  imageTag: latest
  elasticHookEnabled: false    # log webhook KAPALI (Filebeat ile gönderilir)
  resources:
    requests: { cpu: 500m, memory: 512Mi }
    limits: { cpu: "4", memory: 8Gi }

tsa:
  enabled: true
  replicas: 2
  resources:
    requests: { cpu: 200m, memory: 256Mi }
    limits: { cpu: "1", memory: 1Gi }

dragonfly:
  enabled: true
  image: docker.dragonflydb.io/dragonflydb/dragonfly
  imageTag: latest
  nodePort: 31379
  persistence:
    type: local
    storageClass: local-storage
    hostPath: /data/dragonfly-persistent
    nodeName: prd-x-kubw-02        # ⚠️ Pinned to kubw-02
  storageSize: 20Gi
  resources:
    requests: { cpu: 100m, memory: 256Mi }
    limits: { cpu: "1", memory: 2Gi }

management:
  enabled: true
  environment: Development         # ⚠️ PROD'da 'Production' olmalı (chart hedefte düzeltildi)
  replicas: 1                       # PROD'da 2 olmalı (HA, chart hedefte düzeltildi)
  nodePort: 30880
  dragonflyUrl: "dragonfly:6379,password=cozavAwEjicDreeezH0D,abortConnect=false"
  elasticUrl: http://elasticsearch-es-http.smp-observability.svc.cluster.local:9200
  elasticUser: elastic
  elasticPassword: EoJhPgUpRLeDItNenk80tWOD
  mtaApiUrl: http://smpmta-headless.smp-mta.svc.cluster.local:8000
  probeAuth: Basic YWRtaW46U21NdGEyMDI3IUFkbWlu  # admin:SmMta2027!Admin base64
  image:
    # ⚠️ ESKİ GITLAB image — chart hedef ghcr.io/smartmessage/smp-mta-management-api
    # (2025 GitLab → GitHub migrasyonu, helm upgrade ile geçer)
    repository: registry.gitlab.com/smartmessage/development-team/smp.mta.management-repo/smp-mta-management
    tag: dev-ab9da843
    pullSecret: gitlab-registry      # ⚠️ helm upgrade'de `github-imagepull` olacak

monitoring:
  enabled: true
  namespace: smp-observability
  release: kube-exporters          # ⚠️ values-prod.yaml'da 'kube-prometheus' yazıyor — fark var

grafanaDashboard:
  enabled: true
  namespace: smp-observability

networkPolicy:
  enabled: false
```

> ⚠️ **Drift dikkat:** Mevcut live state values'ında `hostname: dev-mta.aka.sm`,
> `environment: Development`, `replicas: 1`, `monitoring.release: kube-exporters`
> — bunlar PROD için doğru değil. `customers/prod-mta/values/smp-mta.yaml` PROD
> doğru değerleri taşıyor (`mta.aka.sm`, Production, 2 replica, kube-prometheus).
> Bir sonraki `helm upgrade`'de bunlar düzelir.

## smp-mta namespace iç yapı

| Kaynak | Tür | Açıklama |
|--------|-----|----------|
| `smpmta` | DaemonSet | Per worker 1 pod. hostNetwork: true. kumomta SMTP server (port 25/465/587 host'ta). nodeSelector: `role=mta`. |
| `smpmta-headless` | Service (headless) | Mgmt console MTA pod'larına direkt DNS A record ile ulaşır (`smpmta-headless.smp-mta.svc:8000`) |
| `smpmta-tsa` | StatefulSet | 2 replica. Traffic Shaping Automation. HTTP API: 8008. |
| `smpmta-tsa-headless` | Service (headless) | TSA peer discovery |
| `dragonfly` | Deployment | 1 replica. Redis-uyumlu, persistent state için. Local PV. |
| `dragonfly` | Service ClusterIP + NodePort 31379 | Cluster içi: `dragonfly:6379`, password env'den |
| `smp-mta-management` | Deployment | 1 replica (PROD'da 2 olmalı). NodePort 30880. UI + API. |
| `smpmta-policy` | ConfigMap | init.lua + shaping.toml + tsa_init.lua (bak: [05-lua-policy.md](05-lua-policy.md)) |
| `smpmta-dkim-keys` | Secret | DKIM private key'leri |
| `smpmta-secrets` | Secret | Mgmt console UI auth (admin user/pass) |
| `gitlab-registry` | Secret (docker-registry) | Image pull |

## Local PV'ler (manuel oluşturulur)

5 local PV var, 4 farklı namespace + 4 farklı worker'a pin'li:

| PV adı | Path | Node | Size | Tüketici |
|--------|------|------|------|----------|
| `dragonfly-data-pv` | `/data/dragonfly-persistent` | `prd-x-kubw-02` | 20Gi | smp-mta/dragonfly |
| `es-data-pv` | `/data/elasticsearch` | `prd-x-kubw-01` | 50Gi | smp-observability ES |
| `grafana-data-pv` | `/data/grafana` | `prd-x-kubw-01` | 5Gi | smp-observability Grafana |
| `prometheus-data-pv` | `/data/prometheus` | `prd-x-kubw-01` | 20Gi | smp-observability Prometheus |
| `smpmta-spool-pv` | `/var/spool/kumomta` (hostPath) | — | 20Gi | smpmta DaemonSet (her node) |

⚠️ Host'lar üzerinde bu dizinlerin önceden var olması gerekir (`mkdir -p`).
⚠️ `prd-x-kubw-01` 3 PV taşıyor → kapasite planlaması burada yapılmalı.
⚠️ `prd-x-kubw-02` Dragonfly state'in tek kopyası — HA değil, snapshot şart.

### Storage class

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: local-storage
provisioner: kubernetes.io/no-provisioner
volumeBindingMode: WaitForFirstConsumer
reclaimPolicy: Retain
```

### Örnek PV (dragonfly)

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: dragonfly-data-pv
spec:
  capacity:
    storage: 20Gi
  accessModes: [ReadWriteOnce]
  storageClassName: local-storage
  persistentVolumeReclaimPolicy: Retain
  local:
    path: /data/dragonfly-persistent
  nodeAffinity:
    required:
      nodeSelectorTerms:
        - matchExpressions:
            - key: kubernetes.io/hostname
              operator: In
              values: [prd-x-kubw-02]
```

Diğer PV'ler aynı pattern, path/node/size farklı.

## DKIM keys (Secret)

`smpmta-dkim-keys` Secret kumomta pod'larına `/opt/kumomta/dkim/<domain>/private.key`
olarak mount edilir.

```bash
# Secret oluşturma (örnek aka.sm + müşteri domain'i)
kubectl -n smp-mta create secret generic smpmta-dkim-keys \
  --from-file=aka.sm/private.key=./dkim-keys/aka.sm.private.pem \
  --from-file=customer1.com/private.key=./dkim-keys/customer1.private.pem
```

DKIM key generate (yeni domain için):
```bash
openssl genrsa -out aka.sm.private.pem 2048
openssl rsa -in aka.sm.private.pem -pubout -outform DER | openssl base64 -A
# Public key DNS'e: default._domainkey.aka.sm TXT "v=DKIM1; k=rsa; p=<base64>"
```

⚠️ **DKIM key kaybı = email reputation reset**. Yeni key DNS'e propagate olana
kadar haftalar email'ler ya delivery fail eder ya da spam'e gider. Keys mutlaka
**off-cluster backup'ta** olmalı (Vault veya operator'ün secure storage).

## Observability (smp-observability namespace)

| Bileşen | Versiyon | Erişim |
|---------|----------|--------|
| ECK Operator | 3.3.x | (operator namespace ayrı) |
| Elasticsearch | 8.18.0 (ECK) | NodePort 30909 / ClusterIP 9200 |
| Kibana | 8.18.0 (ECK) | NodePort 30602 |
| kube-prometheus stack | v3.10.0 | Prometheus 31777, Grafana 32080 |
| Jaeger | v2.16.0 | NodePort 31388 |
| OTel Collector | contrib latest | gRPC 32417, HTTP 32418 |

### ES + Kibana CR (örnek)

```yaml
apiVersion: elasticsearch.k8s.elastic.co/v1
kind: Elasticsearch
metadata:
  name: elasticsearch
  namespace: smp-observability
spec:
  version: 8.18.0
  nodeSets:
    - name: default
      count: 1
      config:
        node.store.allow_mmap: false
      podTemplate:
        spec:
          nodeSelector:
            kubernetes.io/hostname: prd-x-kubw-01
      volumeClaimTemplates:
        - metadata: { name: elasticsearch-data }
          spec:
            accessModes: [ReadWriteOnce]
            storageClassName: local-storage
            resources: { requests: { storage: 50Gi } }
```

Elastic password (ECK auto-rotated):
```bash
kubectl -n smp-observability get secret elasticsearch-es-elastic-user \
  -o jsonpath='{.data.elastic}' | base64 -d
# Live: EoJhPgUpRLeDItNenk80tWOD (2026-05-11)
```

⚠️ ECK her cluster reinstall'da yeni password üretir. smp-mta management
console'da `management.elasticPassword` values'ı bu yeni password ile güncellenmeli.

## Doğrulama

```bash
kubectl -n smp-mta get pods,svc,pvc
# pods: smpmta-{5}, smpmta-tsa-{0,1}, dragonfly-X, smp-mta-management-X (Running)
# svc: smpmta-headless, smpmta-tsa-headless, dragonfly (NodePort 31379), smp-mta-management (NodePort 30880)
# pvc: dragonfly-data → dragonfly-data-pv (Bound)

# SMTP test (worker public IP'sinden)
nc 212.2.200.200 25
# 220 mta.aka.sm ESMTP

# Mgmt console
curl -u admin:SmMta2027!Admin http://10.111.73.71:30880/api/health
# {"status":"ok"}

# Dragonfly
kubectl -n smp-mta exec deploy/dragonfly -- \
  redis-cli -a cozavAwEjicDreeezH0D INFO server | head -10
```

## Bilinen problemler / risk noktaları

1. **Dragonfly tek pod, tek PV.** Persistence local PV ile prd-x-kubw-02'ye pin'li.
   Worker fail olursa Dragonfly state kaybolur (snapshot'tan recovery şart).
2. **smp-mta-management replica: 1.** HA değil; pod restart sırasında UI down olur.
   PROD values'ında 2 olmalı.
3. **smpmta-spool-pv** her worker'ın kendi disk'inde. Spool'da bekleyen mail
   varken worker kaybolursa o mail'ler kaybolur (replay edilemez).
4. **DKIM key kaybı kritik** — off-cluster backup şart.
