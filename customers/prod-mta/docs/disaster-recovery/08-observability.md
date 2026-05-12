# 08 — Observability (smp-observability namespace)

> Prometheus + Grafana + Alertmanager + Elasticsearch + Kibana + Jaeger +
> OTel Collector. Hepsi `smp-observability` namespace'inde, kendi PV'leri
> `prd-x-kubw-01` worker'ında.

## Inventory

| Bileşen | Chart | Helm release | Versiyon | Erişim |
|---------|-------|--------------|----------|--------|
| ECK Operator | `eck-operator` 3.3.2 | `elastic-operator` | 3.3.2 | (operator) |
| Elasticsearch | ECK CR | (CR) | 8.18.0 | NodePort 30909 |
| Kibana | ECK CR | (CR) | 8.18.0 | NodePort 30602 |
| kube-prometheus-stack | 82.17.0 | `kube-prometheus` | v0.89.0 | (umbrella) |
| Prometheus | (içinde) | — | 3.10.0 | NodePort 31777 |
| Grafana | (içinde) | — | (chart) | NodePort 32080 |
| Alertmanager | (içinde) | — | 0.31.1 | ClusterIP |
| Jaeger | `jaeger` 4.6.0 | `jaeger` | 2.16.0 | NodePort 31388 |
| OTel Collector | `opentelemetry-collector` 0.147.1 | `otel-collector` | 0.147.0 | NodePort 4317:31600 / 4318:30525 |

## Erişim URL'leri (worker NodePort üzerinden)

| Servis | URL | Auth |
|--------|-----|------|
| Grafana | http://10.111.73.71:32080 | admin / (kube-prometheus-grafana secret) |
| Prometheus | http://10.111.73.71:31777 | noauth |
| Alertmanager | (ClusterIP only) | — |
| Elasticsearch | http://10.111.73.71:30909 | elastic / `EoJhPgUpRLeDItNenk80tWOD` |
| Kibana | http://10.111.73.71:30602 | elastic / `EoJhPgUpRLeDItNenk80tWOD` |
| Jaeger UI | http://10.111.73.71:31388 | noauth |
| OTel gRPC | 10.111.73.71:31600 | — |
| OTel HTTP | 10.111.73.71:30525 | — |

```bash
# Grafana password
kubectl -n smp-observability get secret kube-prometheus-grafana \
  -o jsonpath='{.data.admin-password}' | base64 -d

# Elastic password (ECK auto-rotated)
kubectl -n smp-observability get secret elasticsearch-es-elastic-user \
  -o jsonpath='{.data.elastic}' | base64 -d
```

## Local PV'ler (kubw-01'de)

| PV | Path | Size | Tüketici |
|----|------|------|----------|
| `es-data-pv` | `/data/elasticsearch` | 50Gi | elasticsearch-es-default-0 |
| `grafana-data-pv` | `/data/grafana` | 5Gi | kube-prometheus-grafana |
| `prometheus-data-pv` | `/data/prometheus` | 20Gi | prometheus-kube-prometheus-kube-prome-prometheus-0 |

⚠️ Hepsi `prd-x-kubw-01` host'unda. Bu worker düşerse Prometheus + Grafana + ES
yeniden schedule olamaz (PVC bind fail). HA için ya replikasyon ya da PV
migration gerekir.

## Grafana Dashboards — SMP MTA / Dragonfly / Nginx APIGateway

### Mevcut durum (2026-05-11)

PROD MTA cluster'da **3 SMP-spesifik dashboard** mevcut. Tüm dashboard ConfigMap'leri
`smp-observability` namespace'inde, label `grafana_dashboard=1` (Grafana sidecar
`NAMESPACE=ALL` ile discovery yapıyor). Grafana UI'da `SmartMessage` folder'ı
altında gözükür.

| ConfigMap | Data key | Dashboard adı | Kaynak chart dosyası |
|-----------|----------|--------------|----------------------|
| `grafana-dashboard-smp-mta` | `smp-mta.json` | SmartMessage - MTA | `smp-observability/files/dashboards/smp-mta.json` |
| `grafana-dashboard-smp-dragonfly` | `smp-dragonfly.json` | SMP Dragonfly | `smp-observability/files/dashboards/smp-dragonfly.json` |
| `grafana-dashboard-nginx-apigateway` | `nginx-apigateway.json` | Nginx API Gateway | `smp-observability/files/dashboards/nginx-apigateway.json` |

### Dashboard kaynak (TEK KAYNAK — smp-observability chart)

Tüm dashboard'lar `smp-observability` chart'ı tarafından deploy edilir.
Template: `smp-helm/smp-observability/templates/grafana-dashboards.yaml`.

Template `Files.Glob "files/dashboards/*.json"` ile **tüm JSON'ları otomatik
render eder**. Yeni dashboard eklemek için:
1. JSON'u `smp-observability/files/dashboards/<name>.json`'a koy
2. Commit → helm upgrade veya ArgoCD sync → ConfigMap otomatik oluşur

Per-dashboard disable (örn. customer'da o servis kurulu değilse):
```yaml
# values.yaml veya customer values
grafanaDashboards:
  smp-oracle: false      # bu dashboard render edilmesin
  smp-kafka: false
```

### PROD MTA özel durum: smp-observability chart YOK

PROD MTA cluster'ında **smp-observability helm release'i kurulu değil** —
ECK/Prometheus/Jaeger/OTel ayrı release'lerle (`elastic-operator`,
`kube-prometheus`, `jaeger`, `otel-collector`).

3 dashboard ConfigMap'i şu an cluster'a **manuel apply** edilmiştir
(2026-05-11). Chart-managed değil ama Grafana sidecar onları yine yükler.

```bash
# Sadece istediğimiz 3 dashboard'u chart kaynaktan render et + apply
cd smp-helm
for name in smp-mta smp-dragonfly nginx-apigateway; do
  cat > /tmp/cm-$name.yaml <<EOF
apiVersion: v1
kind: ConfigMap
metadata:
  name: grafana-dashboard-$name
  namespace: smp-observability
  labels:
    grafana_dashboard: "1"
    app.kubernetes.io/part-of: smp-observability
  annotations:
    k8s-sidecar-target-directory: /tmp/dashboards/SmartMessage
    grafana_folder: SmartMessage
data:
  $name.json: |-
EOF
  sed 's/^/    /' "smp-observability/files/dashboards/$name.json" >> /tmp/cm-$name.yaml
done
kubectl apply --server-side --field-manager=smp-observability-dashboards \
  --force-conflicts -f /tmp/cm-smp-mta.yaml -f /tmp/cm-smp-dragonfly.yaml \
  -f /tmp/cm-nginx-apigateway.yaml
```

### ⚠️ Eskiden var olan duplicate (2026-05-11 temizlendi)

`smp-mta` chart'ında **eskiden** kendi dashboard'u vardı:
- `smp-mta/files/grafana-dashboard.json` (orphan JSON)
- ConfigMap adı: `smpmta-grafana-dashboard` (orphan, eski helm release artığı)

Bu dosyalar + cluster CM'i 2026-05-11'de **silindi** — canonical kaynak
`smp-observability` chart'ı. Drift'i önlemek için `smp-mta/values.yaml`'daki
`grafanaDashboard:` block'u da temizlendi.

### Dashboard güncelleme

1. **Grafana UI'da edit:** Save → Export → JSON download
2. **Chart'a koy:** `smp-helm/smp-observability/files/dashboards/<name>.json` üzerine yaz
3. **Test render:** `helm template smp-observability ./smp-observability -n smp-observability --show-only templates/grafana-dashboards.yaml`
4. **Apply (PROD MTA için manuel — chart kurulu değil):**
   ```bash
   # Yukarıdaki "PROD MTA özel durum" bölümündeki script'i kullan
   ```
5. **Sidecar otomatik reload eder** (~5-10 saniye, log: `Dashboards config reloaded 200 OK`)

⚠️ **Manuel Grafana UI'da değişiklik kalıcı değil!** Sidecar dashboard'u her
config reload'da overwrite eder. Değişiklik için chart'a commit şart.

### İdeal yol (ileride): smp-observability chart kurulumu

PROD MTA cluster'a `smp-observability` chart'ını kurmak şu an riskli — zaten
deploy edilmiş ECK + kube-prometheus release'leri ile çakışır. Tertemiz çözüm:
1. ECK/Prometheus/Jaeger/OTel uninstall
2. smp-observability chart full install (umbrella) — internally aynı bileşenleri kurar
3. Migration süresince observability down (5-10 dk)

Bu open task — şimdilik manuel CM apply mantıklı.

## Prometheus

### Scraping targets

ServiceMonitor'lar:
- `smpmta-podmonitor` (smp-mta ns) — kumomta pod'larındaki Prometheus endpoint'i (port 8000/metrics)
- Cilium ServiceMonitor (kube-system) — Cilium Hubble metrics
- kube-state-metrics, node-exporter, kubelet (standard)

```bash
# Aktif target listesi
curl -s http://10.111.73.71:31777/api/v1/targets | jq '.data.activeTargets[].labels.job' | sort -u
```

### Önemli metrics

| Metric | Açıklama |
|--------|----------|
| `kumomta_message_received_total` | SMTP'den kabul edilen mail (counter) |
| `kumomta_delivered_total{provider}` | Provider başına başarılı delivery |
| `kumomta_failed_total{provider}` | Provider başına fail |
| `kumomta_scheduled_queue_depth` | Bekleyen queue size |
| `kumomta_active_smtp_connections` | Aktif client connection sayısı |
| `kumomta_lua_event_duration_seconds_*` | Lua hook latency histogram |
| `dragonfly_*` | Dragonfly metrics (memory, ops, latency) |

### Prometheus retention

Default: 15d / size 20Gi (PV size'a göre).

## Alertmanager

Aktif ama alert rule **yok** (custom rule eklenmemiş). kube-prometheus-stack standart
alert'leri (NodeFilesystemUsage, KubePodCrashLooping vb.) aktif.

MTA için eklenmesi gereken alert'ler:
- kumomta delivery rate düşüşü
- Dragonfly pod down
- smpmta DaemonSet desired vs ready mismatch
- Queue depth > 100k (warning) / > 1M (critical)
- Lua hook failure spike

## Elasticsearch (ECK) + Kibana

### Veri kullanımı

- **kumomta logs** — Filebeat / Fluent Bit (henüz kurulmadı, plan) `/var/log/kumomta/*.log`
  dosyalarını çekecek → `kumomta-*` index
- **Mgmt console logs** — Serilog ile direkt ES'e → `smpmta-management-*` index
- **OTel traces** — OTel Collector → ES `traces-*` index (alternatif: Jaeger)

### Cluster sağlığı

```bash
# Cluster health
curl -u elastic:EoJhPgUpRLeDItNenk80tWOD \
  http://10.111.73.71:30909/_cluster/health?pretty
# yellow expected (single-node, no replicas)

# Index listesi
curl -u elastic:EoJhPgUpRLeDItNenk80tWOD \
  http://10.111.73.71:30909/_cat/indices?v
```

### Snapshot policy

Otomatik snapshot YOK. PROD'da SLM (Snapshot Lifecycle Management) kurulması
önerilir — bak: https://www.elastic.co/guide/en/elasticsearch/reference/current/snapshots-take-snapshot.html

## Jaeger (distributed tracing)

- Storage: internal (in-memory by default — chart config'ten ES'e bağlanabilir)
- Receiver: OTLP gRPC/HTTP via OTel Collector
- UI: http://10.111.73.71:31388

Mgmt console + kumomta trace gönderirse Jaeger'da görünür.

## OTel Collector

Receiver: 4317 (gRPC) + 4318 (HTTP)
Exporters: Jaeger, Prometheus (remote write), Elasticsearch

Pipeline:
```
App  ─OTLP→  otel-collector  ┬→  Jaeger    (traces)
                              ├→  Prometheus (metrics, remote_write)
                              └→  Elasticsearch (traces/metrics index)
```

## Recreate sırası (sıfırdan)

```bash
export KUBECONFIG=~/.kube/prod-mta-config
kubectl create ns smp-observability

# 1. Local PV'ler (kubw-01 host'unda dizinler hazır olmalı)
ssh root@prd-x-kubw-01 'mkdir -p /data/elasticsearch /data/grafana /data/prometheus'
ssh root@prd-x-kubw-01 'chown -R 1000:1000 /data/elasticsearch /data/grafana /data/prometheus'

# PV manifest'leri ile apply (04-mta-app.md "Local PV'ler" örnek pattern)
# - es-data-pv (50Gi, /data/elasticsearch, prd-x-kubw-01)
# - grafana-data-pv (5Gi, /data/grafana, prd-x-kubw-01)
# - prometheus-data-pv (20Gi, /data/prometheus, prd-x-kubw-01)

# 2. ECK operator
helm install elastic-operator elastic/eck-operator \
  --version 3.3.2 -n smp-observability

# 3. Elasticsearch + Kibana CR
kubectl apply -f - <<'EOF'
apiVersion: elasticsearch.k8s.elastic.co/v1
kind: Elasticsearch
metadata: { name: elasticsearch, namespace: smp-observability }
spec:
  version: 8.18.0
  http:
    service:
      spec: { type: NodePort, ports: [{ port: 9200, nodePort: 30909 }] }
  nodeSets:
    - name: default
      count: 1
      config:
        node.store.allow_mmap: false
      podTemplate:
        spec:
          nodeSelector: { kubernetes.io/hostname: prd-x-kubw-01 }
      volumeClaimTemplates:
        - metadata: { name: elasticsearch-data }
          spec:
            accessModes: [ReadWriteOnce]
            storageClassName: local-storage
            resources: { requests: { storage: 50Gi } }
---
apiVersion: kibana.k8s.elastic.co/v1
kind: Kibana
metadata: { name: kibana, namespace: smp-observability }
spec:
  version: 8.18.0
  count: 1
  elasticsearchRef: { name: elasticsearch }
  http:
    service:
      spec: { type: NodePort, ports: [{ port: 5601, nodePort: 30602 }] }
EOF

# 4. kube-prometheus-stack
helm install kube-prometheus prometheus-community/kube-prometheus-stack \
  --version 82.17.0 -n smp-observability \
  -f kube-prometheus-values.yaml      # grafana.nodePort=32080, prometheus.nodePort=31777

# 5. Jaeger
helm install jaeger jaegertracing/jaeger \
  --version 4.6.0 -n smp-observability \
  -f jaeger-values.yaml

# 6. OTel Collector
helm install otel-collector open-telemetry/opentelemetry-collector \
  --version 0.147.1 -n smp-observability \
  -f otel-collector-values.yaml

# 7. Doğrulama
kubectl -n smp-observability get pods
# 6 Running deployment + 4 StatefulSet (alertmanager, ECK ES, elastic-operator, prometheus)

# 8. SMP MTA dashboard otomatik gelir
# smp-mta chart'ı deploy edildiğinde ConfigMap smpmta-grafana-dashboard
# oluşur, Grafana sidecar ~10s içinde load eder.
```

## Bilinen problemler

1. **Tüm PV'ler tek worker'da (kubw-01).** SPOF. HA için Longhorn migration veya
   PV replikasyon gerekir.
2. **Elasticsearch single-node, replica yok.** Index `health: yellow` normal,
   ama veri kaybı riski var.
3. **Alertmanager kuralları eksik.** MTA-spesifik alert'ler tanımlanmamış.
4. **Kibana 103 restart (memory limit).** Bulutistan PROD'da değil, burada
   sorun yok ama izlenmeli.
5. **Filebeat / Fluent Bit kurulmadı.** kumomta `/var/log/kumomta/*` log'ları
   şu an ES'e gitmiyor — sadece kumomta'nın in-memory log API'sinden
   mgmt console gösteriyor.
