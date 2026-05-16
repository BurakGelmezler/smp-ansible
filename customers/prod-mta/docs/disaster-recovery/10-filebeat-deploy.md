# 10 — Filebeat Deploy (kumomta logs → Elasticsearch)

> **Hedef:** kumomta DaemonSet pod'larının `/var/log/kumomta/*.log` çıktısını
> ECK Filebeat ile Elasticsearch'e basmak. Sonuç: Kibana Discover'da
> `filebeat-kumomta-*` index pattern üzerinden tüm worker'ların log'ları
> arama yapılabilir.
>
> **Şu an:** Filebeat YOK. kumomta pod logs sadece worker'ın local
> `/var/log/kumomta/`'sında, kubectl logs ile pod-by-pod erişilebilir.
>
> **Manifest:** `smp-helm/customers/prod-mta/manifests/filebeat-mta.yaml`
> (ECK Beat CRD — operator-managed DaemonSet)

## Pre-flight check

```bash
export KUBECONFIG=~/.kube/prod-mta-config

# 1. ECK operator var mı?
kubectl -n smp-observability get pods -l control-plane=elastic-operator
# Beklenen: elastic-operator-X-Y   Running

# 2. Elasticsearch CR sağlıklı mı?
kubectl -n smp-observability get elasticsearch elasticsearch
# Beklenen: HEALTH=green|yellow, PHASE=Ready

# 3. Worker label `role=mta`
kubectl get nodes -l role=mta -o name
# Beklenen: 5 worker node

# 4. Worker'larda /var/log/kumomta var mı?
for N in 71 72 73 74 75; do
  ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.$N \
    'sudo ls /var/log/kumomta/ | head -3'
done
# Beklenen: tsa.db + log dosyaları
```

## Deploy

```bash
cd smp-helm
kubectl --kubeconfig ~/.kube/prod-mta-config apply \
  -f customers/prod-mta/manifests/filebeat-mta.yaml

# Bekle (ECK operator DaemonSet'i oluşturur, ~30s)
kubectl --kubeconfig ~/.kube/prod-mta-config -n smp-observability get beat filebeat-mta -w
# Beklenen: HEALTH=green
```

## Verify

```bash
# 1. DaemonSet pod'ları (5 pod, sadece MTA worker'larında)
kubectl --kubeconfig ~/.kube/prod-mta-config -n smp-observability get pods -l beat.k8s.elastic.co/name=filebeat-mta -o wide
# Beklenen: 5 Running pod, nodeSelector=role=mta

# 2. Filebeat log
kubectl --kubeconfig ~/.kube/prod-mta-config -n smp-observability logs daemonset/filebeat-mta-beat-filebeat --tail=20
# Beklenen: "Connection to backoff(elasticsearch(...) established"
# Hata varsa: certificate, network, auth sorunu

# 3. ES'ye index geldi mi
KIBANA_PASS=$(kubectl --kubeconfig ~/.kube/prod-mta-config -n smp-observability \
  get secret elasticsearch-es-elastic-user -o jsonpath='{.data.elastic}' | base64 -d)
curl -k -u elastic:$KIBANA_PASS \
  https://10.111.73.71:30909/_cat/indices/filebeat-kumomta-*?v
# Beklenen: filebeat-kumomta-8.18.0-2026.05.12 ...

# 4. Sample document
curl -k -u elastic:$KIBANA_PASS \
  "https://10.111.73.71:30909/filebeat-kumomta-*/_search?pretty&size=1"
# Beklenen: JSON event, smp_component=smp-mta, smp_cluster=prod-mta
```

## Kibana'da görüntüle

1. Kibana: `http://10.111.73.71:30602`
2. User: `elastic` / `EoJhPgUpRLeDItNenk80tWOD` (ya da güncel ECK rotated)
3. **Discover** → "Create index pattern"
4. Pattern: `filebeat-kumomta-*`
5. Time field: `@timestamp`
6. Sample query: `smp_component:"smp-mta" AND message:*"delivered"*`

## Index lifecycle (ILM)

Filebeat config'inde ILM tanımlı:
- Index pattern: `filebeat-kumomta-{date}-000001`
- Rollover alias: `filebeat-kumomta`
- ⚠️ ILM policy `filebeat-kumomta-policy` **manuel oluşturulmalı** (ES'ye):

```bash
curl -k -u elastic:$KIBANA_PASS -X PUT \
  https://10.111.73.71:30909/_ilm/policy/filebeat-kumomta-policy \
  -H 'Content-Type: application/json' \
  -d '{
    "policy": {
      "phases": {
        "hot": {
          "actions": {
            "rollover": { "max_size": "10gb", "max_age": "1d" }
          }
        },
        "delete": {
          "min_age": "30d",
          "actions": { "delete": {} }
        }
      }
    }
  }'
```

Storage hesabı (kaba):
- kumomta log ~50 MB/gün/worker × 5 worker × 30 gün = 7.5 GB
- es-data-pv = 50 GB → yeterli (50 GB / ~150 GB ES total ile)

## Rollback

```bash
kubectl --kubeconfig ~/.kube/prod-mta-config -n smp-observability \
  delete beat filebeat-mta
# DaemonSet otomatik silinir, pod'lar kapanır
# Index'ler ES'de duruyor (ILM ile süresi gelince silinir)
```

## Open tasks (sonraki iyileştirmeler)

1. **Filebeat ServiceMonitor** — kendi metrics'lerini Prometheus'a scrape ettir (job: filebeat-mta)
2. **Kibana Saved Searches + Dashboard** — kumomta için (bounce rate, delivery, queue stats over time)
3. **Alert Kibana üstünden** — örn. error rate spike, "Connection refused" log pattern (Kibana alerting eklentisi ile)
4. **DEV/UAT parite** — bu deployment PROD MTA'ya özel. DEV cluster'da Filebeat YOK. İleride parity için DEV'e de eklenmeli (smp-observability chart'a Beat resource ekle).

## Bilinen sorunlar / dikkat noktaları

- **kumomta JSON log değil olursa** — ndjson parser fail eder. Filebeat hata loglarına bak.
- **/var/log/kumomta** worker'da rotation yok varsayılıyor — disk dolarsa kumomta yazma fail eder. logrotate config gerek (ayrı runbook).
- **ECK'nin ES password rotation** — Filebeat ECK injected password ile çalışır, otomatik rotate sırasında secret reload + Filebeat pod restart.
- **Network policy** — şu an smp-mta NetworkPolicy disabled. Eğer ileride enable edilirse Filebeat → ES TCP/9200 izni eklenmeli.
