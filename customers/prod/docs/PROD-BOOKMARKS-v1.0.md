# SmartMessage PROD — Bookmarks & Quick Access

**Version:** 1.0 | **Tarih:** 2026-05-01 | **Ortam:** PROD | **DC:** Bulutistan (Y)

> Tüm UI, API endpoint, NodePort + credential özet. Browser'a import için tarayıcı bookmark export'u (HTML/JSON) gerekirse `tools/bookmarks-import.html` üretilebilir.
>
> **NodePort host:** Tüm NodePort URL'leri herhangi bir K8s worker IP üzerinden çalışır. Convention: birincil olarak `10.51.165.163` (`prd-y-kubw-01`) kullanılır. Worker fail-over olursa diğer worker'lar da aynı NodePort'u dinler.
>
> **kube-vip VIP:** `10.51.165.160` — control-plane HA endpoint (kube-apiserver :6443, Vault :30820 vb. yüksek SLA gerektiren NodePort'lar burada).

---

## 0. Hızlı Komut Bağlantıları

```bash
# kubeconfig
export KUBECONFIG=~/.kube/prod-direct-config

# K8s API server (kube-vip VIP üstünden)
kubectl --server=https://10.51.165.160:6443 get nodes

# ArgoCD CLI
argocd login 10.51.165.163:31080 --username admin --password 'ZB-vxr7rkIn2-BQi' --insecure --grpc-web

# Vault CLI (PROD)
export VAULT_ADDR=http://10.51.165.160:30820
export VAULT_TOKEN=hvs.tcxizwM0A9KG9eWF7D7PlM43
vault status
vault kv list smp/prod/

# Helm — release listesi
helm ls -A
```

---

## 1. K8s & Cluster

| Bileşen | URL / Endpoint | Auth | Sürüm |
|---------|----------------|------|-------|
| **kube-apiserver (VIP)** | `https://10.51.165.160:6443` | client-cert (kubeconfig) | RKE2 v1.35.3+rke2r3 |
| kube-apiserver (kubm-01 doğrudan) | `https://10.51.165.161:6443` | client-cert | — |
| kube-apiserver (kubm-02 doğrudan) | `https://10.51.165.162:6443` | client-cert | — |
| kube-apiserver (kubm-03 doğrudan) | `https://10.51.165.168:6443` | client-cert | — |
| **Hubble UI** | http://10.51.165.163:31235 | noauth (cluster-internal) | Cilium 1.19.x |
| **Longhorn UI** | (ClusterIP only — port-forward kullan) | noauth | v1.11.1 |
| Longhorn UI port-forward | `kubectl -n longhorn-system port-forward svc/longhorn-frontend 8080:80` → http://localhost:8080 | — | — |

Node SSH tablosu için → `PROD-VM-INVENTORY-v1.0.md §1`.

---

## 2. ArgoCD (smp-delivery namespace)

| Bilgi | Değer |
|-------|-------|
| **HTTP** | http://10.51.165.163:31080 |
| **HTTPS** | https://10.51.165.163:31443 (self-signed) |
| **Admin** | `admin` / `ZB-vxr7rkIn2-BQi` |
| Bcrypt hash (argocd-secret) | `$2a$10$69X.UX2I0WpaBr2ENfy2k.QnrEHlt2PObxaToa2u9DK/LswjqlwuK` |
| Repo (app-of-apps) | `smp-helm/customers/prod/smp-delivery/parent-app.yaml` |

ArgoCD Apps (2026-05-01 17:00):

| App | Sync | Health |
|-----|------|--------|
| elastic-operator | ✅ Synced | ✅ Healthy |
| haproxy | ✅ Synced | ✅ Healthy |
| jaeger | ✅ Synced | ✅ Healthy |
| keda | ✅ Synced | ⚠️ Degraded |
| kube-prometheus | ✅ Synced | ✅ Healthy |
| longhorn-system | ⚠️ OutOfSync | ⚠️ Missing |
| rancher | ✅ Synced | ✅ Healthy |
| vault-secrets-operator | ✅ Synced | ✅ Healthy |
| vault-secret-syncs | ✅ Synced | ✅ Healthy |
| smp-api | ⚠️ OutOfSync | ⚠️ Degraded |
| smp-router | ⚠️ OutOfSync | ⚠️ Degraded |
| smp-ui | ⚠️ OutOfSync | ⚠️ Missing |
| smp-observability | ⚠️ OutOfSync | ⚠️ Unknown |
| smp-delivery | ⚠️ OutOfSync | ✅ Healthy |

> **Not:** smp-* app'lerin Degraded/OutOfSync olması beklenen (kubw-04 + disk grow yarına ertelendi). Worker disk grow + ES PVC schedule sonrası reconcile.

---

## 3. Vault HA (smp-secret namespace)

| Bilgi | Değer |
|-------|-------|
| **External (VIP)** | http://10.51.165.160:30820 |
| External (worker doğrudan) | http://10.51.165.163:30820 |
| K8s internal | `http://vault.smp-secret.svc.cluster.local:8200` |
| Vault Active (leader) | http://10.51.165.163:32357 |
| Vault Standby | http://10.51.165.163:30739 |
| Version | 1.21.4 |
| **Root token** | `hvs.tcxizwM0A9KG9eWF7D7PlM43` |
| Storage | Raft HA, 3 pod (vault-0/1/2), Longhorn 10Gi data + 5Gi audit |
| KV path | `smp/` (v2) — `smp/prod/`, `smp/system/`, `smp/infrastructure/`, `smp/data/` |
| PKI | Root CA + Intermediate CA |
| PKI AppRole role_id | `6a6861b5-5d56-eced-1d56-31b892ecea75` |
| PKI AppRole secret_id | `36a2e62b-95c8-2838-c5f6-e3fc6510068c` |

Unseal keys (5 share, threshold 3) → `PROD-ACCESS-v1.0.md §7.1` veya `customers/prod/group_vars/all/vault.yml` (vault-encrypted).

---

## 4. Observability (smp-observability namespace)

### 4.1 UI/Dashboard

| Bileşen | URL | Auth | Sürüm |
|---------|-----|------|-------|
| **Grafana** | http://10.51.165.163:32080 | `admin` / `ZrhProd2026!Grafana` | 12.4.2 |
| **Kibana** | http://10.51.165.163:30602 | `elastic` / `Eoet7vk4DgNq741TCaHnvdmf` | 8.19.14 ECK |
| **Jaeger UI** | http://10.51.165.163:31388 | noauth | 2.16.0 |
| **Prometheus** | http://10.51.165.163:31777 | noauth | v3.10.0 |
| Prometheus reloader | http://10.51.165.163:30228 | noauth | — |

### 4.2 Telemetry endpoints

| Bileşen | Endpoint | Protocol |
|---------|----------|----------|
| OTel Collector gRPC | `10.51.165.163:32417` | OTLP/gRPC |
| OTel Collector HTTP | `10.51.165.163:32418` | OTLP/HTTP |
| OTel metrics scrape | `10.51.165.163:32354` | Prometheus |
| OTel prom-exporter | `10.51.165.163:31733` | Prometheus |
| APM Server | `10.51.165.163:31200` | Elastic APM |
| Elasticsearch | `http://10.51.165.163:30909` | HTTP/REST |

### 4.3 Alertmanager

ClusterIP only — `kube-prometheus-alertmanager.smp-observability.svc.cluster.local:9093`.
Port-forward: `kubectl -n smp-observability port-forward svc/kube-prometheus-alertmanager 9093:9093`.

---

## 5. Rancher (cattle-system namespace)

| Bilgi | Değer |
|-------|-------|
| URL | (NodePort henüz ingress ile dış erişime açılmadı) |
| Bootstrap admin | `admin` / `ZrhR@ncher2026!5ea4ec28` |
| Versiyon | 2.13.3 |

Port-forward erişim: `kubectl -n cattle-system port-forward svc/rancher 8443:443` → https://localhost:8443.

---

## 6. HAProxy (smp-ingress namespace) — Data Layer Proxy

| Bilgi | Değer |
|-------|-------|
| **Stats UI** | http://10.51.165.163:30989 | Sürüm: 3.3.5 |
| Backends (data layer external) | PG primary :30502 / replica :30503, RMQ :32548 / SSL :32134, RMQ Mgmt :32447 / SSL :31410 |

> Data layer (PG/Mongo/Redis/RMQ) bu cluster'da değil, dış sunucularda (10.135.9.230, 10.51.165.122/123/124, 10.51.165.174/175/176). HAProxy K8s pod'u sadece TLS proxy. Detay: `PROD-ACCESS-v1.0.md §13`.

---

## 7. APGW (DMZ)

| Bilgi | Değer |
|-------|-------|
| Public LB | `45.145.21.168` (80, 443, 25, 465, 587) |
| APGW-01 internal | `10.135.9.50` |
| APGW-02 internal | `10.135.9.51` |
| TLS | `*.smartmessage.com` wildcard |
| Public DNS | api.smartmessage.com, app.smartmessage.com, cdn.smartmessage.com → `45.145.21.168` |

### 7.1 Test komutları

```bash
# Health
curl -I https://api.smartmessage.com/health
curl -I https://app.smartmessage.com/health
curl -I https://cdn.smartmessage.com/

# SMTP
swaks --to test@example.com --server 45.145.21.168:25 --from monitor@smartmessage.com
swaks --to test@example.com --server 45.145.21.168:587 --auth-user u --auth-password p
```

---

## 8. SeaweedFS (data, distributed)

| Bilgi | Değer |
|-------|-------|
| Cluster | 3 node distributed (master+volume+filer+s3 her node'da) |
| Master UI | http://10.51.165.184:9333 |
| S3 Endpoint | http://10.51.165.184:8333 |
| Filer | http://10.51.165.184:8888 |
| Volume | http://10.51.165.184:8080 |
| Replication | 001 (1 ek kopya farklı volume server'da) |
| S3 Admin | `swfs_admin` — pwd Vault: `smp/prod/Prod_Swfs_Admin` |
| S3 App | `swfs_app` — pwd Vault: `smp/prod/Prod_Swfs_App` |

```bash
# Test
export AWS_ACCESS_KEY_ID=swfs_admin
export AWS_SECRET_ACCESS_KEY=$(vault kv get -field=password smp/prod/Prod_Swfs_Admin)
aws --endpoint-url http://10.51.165.184:8333 s3 ls
aws --endpoint-url http://10.51.165.184:8333 s3 mb s3://test-bucket
```

---

## 9. Cluster Versiyon Tablosu (2026-05-01)

| Bileşen | Sürüm | Namespace | NodePort/URL |
|---------|-------|-----------|--------------|
| RKE2 | v1.35.3+rke2r3 | — | API: 6443 (VIP 10.51.165.160) |
| Cilium | v1.19.x | kube-system | — |
| Hubble UI | v1.19.x | kube-system | 31235 |
| KubeProxy | Disabled (Cilium KPR) | — | — |
| CoreDNS | RKE2 vendored | kube-system | — |
| Ingress Nginx | RKE2 vendored | kube-system | hostNetwork :80/:443 (ingress-nginx-controller) |
| Metrics Server | RKE2 vendored | kube-system | — |
| Longhorn | v1.11.1 | longhorn-system | UI ClusterIP |
| Vault HA | 1.21.4 | smp-secret | 30820 |
| Prometheus | v3.10.0 (operator) | smp-observability | 31777 |
| Grafana | 12.4.2 | smp-observability | 32080 |
| Alertmanager | (kube-prometheus-stack) | smp-observability | ClusterIP |
| Elasticsearch | 8.19.14 (ECK) | smp-observability | 30909 |
| Kibana | 8.19.14 (ECK) | smp-observability | 30602 |
| ECK Operator | 3.x | smp-observability | — |
| Jaeger | 2.16.0 | smp-observability | 31388 |
| OTel Collector | contrib | smp-observability | 32417 (gRPC), 32418 (HTTP) |
| APM Server | (ECK) | smp-observability | 31200 |
| ArgoCD | v3.3.5 | smp-delivery | 31080 / 31443 |
| Rancher | 2.13.3 | cattle-system | port-forward |
| KEDA | 2.19.0 | keda | — |
| HAProxy | 3.3.5 | smp-ingress | 30989 (stats) |

---

## 10. Browser Bookmarks (HTML import)

Aşağıdaki HTML'i `prod-bookmarks.html` olarak kaydet, Chrome/Firefox import et (Settings → Bookmarks → Import bookmarks → choose file).

```html
<!DOCTYPE NETSCAPE-Bookmark-file-1>
<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">
<TITLE>SmartMessage PROD Bookmarks</TITLE>
<H1>Bookmarks</H1>
<DL><p>
  <DT><H3>SmartMessage PROD</H3>
  <DL><p>
    <DT><H3>Public</H3>
    <DL><p>
      <DT><A HREF="https://api.smartmessage.com">PROD API (api.smartmessage.com)</A>
      <DT><A HREF="https://app.smartmessage.com">PROD UI (app.smartmessage.com)</A>
      <DT><A HREF="https://cdn.smartmessage.com">PROD CDN (cdn.smartmessage.com)</A>
    </DL><p>
    <DT><H3>K8s & Cluster</H3>
    <DL><p>
      <DT><A HREF="http://10.51.165.163:31235">Hubble UI (Cilium)</A>
    </DL><p>
    <DT><H3>GitOps & Platform</H3>
    <DL><p>
      <DT><A HREF="http://10.51.165.163:31080">ArgoCD</A>
    </DL><p>
    <DT><H3>Observability</H3>
    <DL><p>
      <DT><A HREF="http://10.51.165.163:32080">Grafana</A>
      <DT><A HREF="http://10.51.165.163:31777">Prometheus</A>
      <DT><A HREF="http://10.51.165.163:30602">Kibana</A>
      <DT><A HREF="http://10.51.165.163:31388">Jaeger UI</A>
      <DT><A HREF="http://10.51.165.163:30909">Elasticsearch (REST)</A>
    </DL><p>
    <DT><H3>Vault & Secrets</H3>
    <DL><p>
      <DT><A HREF="http://10.51.165.160:30820">Vault HA (VIP)</A>
      <DT><A HREF="http://10.51.165.163:30820">Vault HA (worker direct)</A>
    </DL><p>
    <DT><H3>SeaweedFS</H3>
    <DL><p>
      <DT><A HREF="http://10.51.165.184:9333">SeaweedFS Master</A>
      <DT><A HREF="http://10.51.165.184:8333">SeaweedFS S3</A>
      <DT><A HREF="http://10.51.165.184:8888">SeaweedFS Filer</A>
    </DL><p>
    <DT><H3>Data Layer Proxy</H3>
    <DL><p>
      <DT><A HREF="http://10.51.165.163:30989">HAProxy Stats</A>
    </DL><p>
  </DL><p>
</DL><p>
```

---

## 11. Change Log

| Tarih | Değişiklik |
|-------|------------|
| 2026-05-01 | v1.0 — İlk sürüm. Tüm UI/API/NodePort + credential özet, browser bookmark HTML eklendi. |
