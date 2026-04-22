# SmartMessage Platform — Delivery Report

**Customer:** ZURICH
**Deployment:** PROD
**Rendered:** 2026-04-22T12:17:19Z
**Prepared by:** SmartMessage DevOps Team

---

## 1. Executive Summary

The SmartMessage Platform (SMP) has been deployed in the Customer's data centre. The delivery covers the full infrastructure stack (Kubernetes, HA data layer, TLS PKI, centralised observability, cluster-management UI) and the SMP application suite (REST APIs, background workers, Web UI).

Public DNS and the wildcard TLS certificate remain as Customer action items — see **§8**.

| Category | Status |
|----------|--------|
| Kubernetes cluster (RKE2) | ✅ 6 nodes (3 control-plane + 3 worker) |
| Cluster networking | ✅ Cilium + Hubble |
| Cluster storage | ✅ Longhorn (distributed block, 3 replicas) |
| Data layer (HA) | ✅ PostgreSQL × 3, MongoDB × 3, Redis × 3, RabbitMQ × 3, etcd × 3 |
| Object storage | ✅ SeaweedFS × 1 (S3) |
| TLS PKI | ✅ HashiCorp Vault (Root + Intermediate CA) |
| Observability | ✅ Elastic stack + Prometheus/Grafana + Jaeger + APM + OTel |
| Cluster management UI | ✅ Rancher |
| SMP platform services | ✅ Deployed |
| Public DNS & TLS wildcard | ⏳ Pending Customer |

---

## 2. Network Topology

```
                 Internet
                    |
             [Customer NAT / DNS]
                    |
              API Gateway VIP 
                    |
                    v
  +-----------------------------------------+
  |    KUBERNETES CLUSTER (RKE2)            |
  |    Control-plane VIP: 192.168.74.50     |
  |                                         |
  |    3 x control-plane nodes (etcd HA)   |
  |    3 x worker nodes                    |
  |    CNI: Cilium + Hubble                 |
  |    Storage: Longhorn (3 replicas)       |
  +-----------------------------------------+
                    |
                    v
       +------------+------------+
       |                         |
  Data Layer (15 VMs)      Object Storage (1 VMs)
  PostgreSQL, MongoDB,         SeaweedFS (S3)
  Redis, RabbitMQ, etcd
```

### Subnet Allocation

| Zone | CIDR | Purpose |
|------|------|---------|
| K8s pod network | `10.42.0.0/16` | Inter-pod (Cilium) |
| K8s service network | `10.43.0.0/16` | ClusterIP services |

---

## 3. Resource Summary

| Metric | Value |
|--------|-------|
| Total virtual machines | 24 |
| Kubernetes nodes | 6 |
| Data-layer VMs | 15 |
| Operating system | Rocky Linux 9.7 |

---

## 4. Platform Services Deployed

| Namespace | Services |
|-----------|----------|
| `smp-api` | REST APIs (Audience, Campaign, Campaign Router, Common, Content Builder, Event Action, Identity Server, Journey Builder, OTP, Permission, Recipient Source) |
| `smp-worker` | Background workers (Audience, Campaign, Common, Event Action, GSM Reporter, OTP, Permission) |
| `smp-ui` | Platform UI + Router UI |
| `smp-secret` | HashiCorp Vault HA (PKI + secrets) |
| `smp-observability` | Elasticsearch, Kibana, APM, Prometheus, Grafana, Jaeger, OpenTelemetry |
| `smp-ingress` | HAProxy (internal LB for Patroni / RabbitMQ) |
| `cattle-system` | Rancher + cert-manager |
| `longhorn-system` | Longhorn (distributed block storage) |
| `smp-delivery` | ArgoCD (GitOps — app-of-apps syncs the entire stack from git) |
| `kube-system` | RKE2 + Cilium + Hubble (relay + UI) |

---

## 5. Security Posture

- **TLS everywhere** — internal service-to-service uses X.509 certs issued by an internal CA (HashiCorp Vault Intermediate CA). Certs auto-rotate.
- **Credential management** — every password is generated at install time and stored in Vault KV (`smp-admin/prod/*`). No passwords in git.
- **Rancher admin** — random password generated at install, stored in the `rancher-admin-password` K8s Secret (`cattle-system`).
- **SSH access** — per-VM unique root passwords (ansible-vault encrypted); day-to-day administration uses the `thor` non-root user with SSH-key auth and scoped sudo.
- **Vault HA** — 3-node Raft cluster, Shamir seal (5 keys / threshold 3).

---

## 6. Application Access Endpoints

Uygulama servisleri, Customer public DNS kayıtları oluşturulduktan sonra aşağıdaki URL'ler üzerinden erişilebilir olur (tümü API Gateway VIP'i üzerinden wildcard TLS ile yayınlanır):

| Servis | Public URL | Kullanım |
|--------|------------|----------|
| SMP REST API | `https://api.<customer-domain>` | Tüm platform API çağrıları (Campaign, Audience, Content Builder, vb.) |
| Identity / OIDC | `https://api.<customer-domain>/identity` | OAuth2 / OpenID Connect authority. Discovery: `/identity/.well-known/openid-configuration` |
| Common Swagger (API discovery) | `https://api.<customer-domain>/common/swagger/index.html` | Interactive API browser |
| Platform UI | `https://app.<customer-domain>/ui/account/login` | SMP Web UI (backoffice) |
| Router UI | `https://r.<customer-domain>/router` | Campaign router admin |
| CDN / Media | `https://cdn.<customer-domain>` | Public media assets (SeaweedFS S3 üzerinden) |
| Click / Open Tracking | `https://r.<customer-domain>/t/<campaign-id>` | Email/SMS kampanya tracking linkleri |

### 6.1 Authentication

- **OAuth 2.0 / OpenID Connect** (Authority: `https://api.<customer-domain>/identity`).
- API ve UI, Identity Server üzerinden kimlik doğrulaması yapar.
- Client credentials (client_id + client_secret) SmartMessage tarafından müşteriye sealed envelope ile teslim edilir. Tipik grant types: `password`, `client_credentials`, `authorization_code` (UI için).
- Access token lifetime: 1 saat (refresh token ile yenilenir).

### 6.2 Rate limits & Quotas

- API Gateway üzerinde IP-başı varsayılan rate-limit: `500 req/dk` (müşteri talebine göre revize edilir).
- SMS / email gönderim kotaları ayrı SMP iş kurallarında tanımlı.

### 6.3 S3 / CDN

- S3 API endpoint (dahili erişim): `http://<SeaweedFS>:8333` — public erişim `https://cdn.<customer-domain>` reverse-proxy üzerinden.
- Bucket, access key + secret key müşteriye sealed envelope ile verilir. IAM scope'u yalnızca `cdn/` path'ine sınırlı (tam admin değil).

---

## 7. Observability Access

All endpoints reachable from the Customer internal network via VIP `192.168.74.50`.

| Service | Port | URL |
|---------|------|-----|
| Grafana | 32080 | `http://192.168.74.50:32080` |
| Prometheus | 31777 | `http://192.168.74.50:31777` |
| Kibana | 30602 | `http://192.168.74.50:30602` |
| Elasticsearch | 30909 | `http://192.168.74.50:30909` |
| Jaeger UI | 31388 | `http://192.168.74.50:31388` |
| APM Server | 31200 | `http://192.168.74.50:31200` |
| Rancher | 31443 (HTTPS) | `https://192.168.74.50:31443` |
| ArgoCD | 31180 | `http://192.168.74.50:31180` |
| Longhorn | 32088 | `http://192.168.74.50:32088` |

Credentials are provided in a sealed envelope at project hand-over and can be refreshed any time from Vault KV / K8s Secrets (see `ZRH-ACCESS-v2.0.md` in the operator bundle).

---

## 8. Customer Action Items

### 7.1 Public DNS records

The Customer creates the following records pointing at the API Gateway public NAT:

| Record | Hostname | Purpose |
|--------|----------|---------|
| A / CNAME | `api.<customer-domain>` | SMP REST API (includes `/identity/*` — no separate OIDC subdomain) |
| A / CNAME | `app.<customer-domain>` | SMP Web UI |
| A / CNAME | `cdn.<customer-domain>` | Media / CDN (S3) |
| A / CNAME | `r.<customer-domain>` | Campaign click / open tracking |

A wildcard (`*.<customer-domain>`) is acceptable.

### 7.2 Wildcard TLS certificate

Customer provides a publicly-trusted wildcard TLS certificate for `*.<customer-domain>` (PEM: full chain + private key + issuing CA). Once delivered, SmartMessage applies it to the API Gateway within one business day.

### 7.3 Outbound firewall

The PROD subnet needs egress for:
- DNS (UDP/53), NTP (UDP/123)
- HTTPS (TCP/443) — container registry + OS mirrors
- SMTP (TCP/25 or 587) — only if Customer MTA is in scope

---

## 9. Support Model

- **Business-hours support** via Customer support portal in Customer time zone.
- **On-call escalation** for P1 outages per the signed SLA.
- **Change management** — all infra changes tracked in SmartMessage GitLab (GitOps), reviewed by a senior engineer before apply.

---

## 10. Hand-over Artefacts

| Artefact | Format |
|----------|--------|
| Kubernetes kubeconfig (read-only + admin variants) | Text file |
| Sealed credentials envelope (Vault keys, Rancher admin, DB admin) | Printed + digital (encrypted) |
| Backup / restore / DR runbook | PDF |
| Certificate-rotation runbook | PDF |
| Scaling procedures runbook | PDF |
| Network topology diagram | Visio + PDF |
| This delivery report | PDF |

---

*This report contains no secrets or credentials. Operator access details are in the separate `ZRH-ACCESS-v2.0.md` document under internal access control.*
