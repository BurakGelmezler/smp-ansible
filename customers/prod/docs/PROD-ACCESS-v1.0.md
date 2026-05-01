# SmartMessage PROD — Access Reference

**Version:** 1.0 | **Tarih:** 2026-05-01 | **Ortam:** PROD | **DC:** Bulutistan (Y)

> **Hand-maintained** — `customer-docs` role tarafından yazılmaz.
> VM envanteri + per-VM SSH cred için: `PROD-VM-INVENTORY-v1.0.md`.
> Bu dosya **uygulama/servis credential'ları + operasyonel erişim** içindir.

---

## 0. Status (2026-05-01)

Bu kurulum **devam ediyor**. Aşağıdaki bölümler tier ilerledikçe doldurulacak.

| Tier | Durum |
|------|-------|
| Tier 0 — VM Hardening (5 yeni VM) | Hazırlanıyor |
| Tier 0 — VM Hardening (6 K8s VM) | **Beklemede** (SSH cred mismatch, Bulutistan'dan bekleniyor) |
| Tier 1 — K8s yeniden kurulum | Beklemede |
| Tier 2 — smp-sre + Vault HA | Beklemede |
| Tier 3 — SWFS + customer data CA bundle | Beklemede |
| Tier 4 — APGW + ArgoCD altyapı | Beklemede |
| smp-worker (ayrı onayla) | EN SON |

---

## 1. Ansible-Vault Password

```
Password: 2fzVP5LwVmI78EyIQkpR
File:     ~/.config/ansible/prod-vault-pass
```

---

## 2. K8s Cluster (planlanan)

| Key | Value |
|-----|-------|
| Environment | PROD |
| K8s Distribution | RKE2 v1.35.x (releases/v2.14.2.yml) |
| CNI | Cilium + Hubble v1.19.x (eBPF, kubeProxy replaced) |
| Ingress | rke2-ingress-nginx (hostNetwork) |
| Storage | Longhorn (default StorageClass) — NFS yok artık |
| OS | Rocky Linux 9.7 |
| Pod CIDR | 10.42.0.0/16 |
| Service CIDR | 10.43.0.0/16 |
| API Server | `https://10.51.165.160:6443` (kube-vip VIP) |
| Control-plane VIP | `10.51.165.160` (kube-vip, `ens192`) |
| VLAN | 10.51.165.0/24 (PROD) + 10.135.9.0/24 (DMZ) |

**Node tablo:** `PROD-VM-INVENTORY-v1.0.md §1`.

**RKE2 Token:** Tier 1 sırasında üretilir (`openssl rand -hex 32`), `vault.yml::vault_rke2_token`'a yazılır.

---

## 3. Public Load Balancer

| Public IP | Port | Backend | Backend Port |
|-----------|------|---------|--------------|
| 45.145.21.168 | 80 | prd-y-apgw-01/02 (10.135.9.50/51) | 80 |
| 45.145.21.168 | 443 | prd-y-apgw-01/02 | 443 |
| 45.145.21.168 | 25 | prd-y-apgw-01/02 | 30806 |
| 45.145.21.168 | 465 | prd-y-apgw-01/02 | 30816 |
| 45.145.21.168 | 587 | prd-y-apgw-01/02 | 30815 |

L4 LB; APGW nodes active/active. APGW arası keepalived YOK.

---

## 4. Public DNS (planlanan)

| Hostname | A Record | Notes |
|----------|----------|-------|
| api.smartmessage.com | 45.145.21.168 | API ingress |
| app.smartmessage.com | 45.145.21.168 | UI ingress |
| cdn.smartmessage.com | 45.145.21.168 | CDN (SeaweedFS S3 üzeri) |

DNS kayıtları **Tier 4 öncesi** açılmalı.

---

## 5. APGW (Tier 4'te kurulacak)

| Bilgi | Değer |
|-------|-------|
| Nodes | prd-y-apgw-01 (10.135.9.50), prd-y-apgw-02 (10.135.9.51) |
| TLS Cert | `*.smartmessage.com` wildcard (`certs/smartmessage.com/wildcard.{crt,key,pem}`) |
| TLS Mode | Tier 4 öncesi: static cert kopyala. Tier 4 sonrası: vault-agent KV (`smp/data/apgw_tls`) |
| HA | Public LB üstte → keepalived **kapalı** |
| CDN Host | cdn.smartmessage.com, `/var/cache/nginx/cdn` 20G |

---

## 6. SeaweedFS (Tier 3'te kurulacak)

| Bilgi | Değer |
|-------|-------|
| Cluster | 3 node distributed (master+volume+filer+s3 her node'da) |
| Nodes | 10.51.165.184/185/186 |
| Replication | 001 (1 ek kopya farklı volume server'da) |
| Master UI | `http://10.51.165.184:9333` |
| S3 Endpoint | `http://10.51.165.184:8333` |
| Filer | `http://10.51.165.184:8888` |
| S3 Admin | `swfs_admin` / Vault `Prod_Swfs_Admin` |
| S3 App | `swfs_app` / Vault `Prod_Swfs_App` |

---

## 7. Vault (Tier 2'de kurulacak)

| Bilgi | Değer |
|-------|-------|
| Deployment | K8s HA Raft (3-pod, namespace `vault`) |
| Version | 1.21.x |
| External URL | `http://10.51.165.160:30820` (Tier 1 sonrası, kube-vip aktif olunca) |
| K8s URL | `http://vault.vault.svc.cluster.local:8200` |
| Storage | File (Raft) |
| KV Engine | `smp/` (v2), path: `smp/prod/` |
| Admin Token | TBD (Tier 2 bootstrap'tan sonra `vault.yml`'a encrypt'lenir) |
| Unseal Keys | TBD (5 share, threshold 3) — operatör güvenli yedek |

### Customer-provided data layer connection (Tier 2 sonrası)
Sen vereceksin → `smp/prod/`'a yazılır:
- `Prod_Sql_Default` — PostgreSQL connection (host:port + creds)
- `Prod_Sql_Replica`
- `Prod_Mongo_Default`
- `Prod_Mongo_History`
- `Prod_Redis_Default`
- `Prod_Rabbit_Default`
- + ilgili CA cert'leri K8s Secret olarak yüklenir (`pgsql-crt-secret`, vb.)

---

## 8. Observability (Tier 4'te kurulacak)

ECK Operator + Elasticsearch + Kibana + Prometheus + Grafana + Alertmanager + Jaeger + OTel Collector. Tüm bileşenler Tier 4 ArgoCD app-of-apps sync'i ile gelir. URL'ler kurulum sonrası buraya yazılır.

---

## 9. ArgoCD (Tier 4'te kurulacak)

App-of-apps: `smp-helm/customers/prod/smp-delivery/parent-app.yaml`. Sync sırası:
1. elastic-operator, longhorn-system (zaten Tier 1)
2. kube-prometheus, jaeger, keda, rancher
3. haproxy (data layer LB pod), smp-observability
4. smp-delivery, smp-api, smp-router, smp-ui (full)
5. **smp-worker → ayrı onayla, EN SON**

---

## 10. CDP Spark (mevcut, DOKUNULMAYACAK)

`prd-y-sprk-01/02/03` (10.51.165.205-207). Hardened (root SSH + password disabled cluster-wide; thor + `~/.ssh/thor_prod_spark_ed25519` ed25519 key only). Detay: `_archive/PROD-ACCESS-v1.0.md`.

---

## 11. Doruk MTA PROD (scope dışı, sonra)

`prd-x-kubm-01` + `prd-x-kubw-01..05` (10.111.73.x, 212.2.200.194-198 public). Bu işin scope'u dışında.

---

## 12. Change Log

| Tarih | Değişiklik |
|-------|------------|
| 2026-05-01 | v1.0 — İlk sürüm. customers/prod/ inventory + thor SSH key + vault password + 5 VM host_vars (encrypted) hazırlandı. Tier 0 öncesi. |
