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
| SMP REST API | `https://smp-api.<customer-domain>` | Tüm platform API çağrıları (Campaign, Audience, Content Builder, vb.) |
| Identity / OIDC | `https://smp-api.<customer-domain>/identity` | OAuth2 / OpenID Connect authority. Discovery: `/identity/.well-known/openid-configuration` |
| Common Swagger (API discovery) | `https://smp-api.<customer-domain>/common/swagger/index.html` | Interactive API browser |
| Platform UI | `https://smp-app.<customer-domain>/ui/account/login` | SMP Web UI (backoffice) |
| Router UI | `https://smp-r.<customer-domain>/router` | Campaign router admin |
| CDN / Media | `https://smp-cdn.<customer-domain>` | Public media assets (SeaweedFS S3 üzerinden) |
| Click / Open Tracking | `https://smp-r.<customer-domain>/t/<campaign-id>` | Email/SMS kampanya tracking linkleri |

### 6.1 Authentication

- **OAuth 2.0 / OpenID Connect** (Authority: `https://smp-api.<customer-domain>/identity`).
- API ve UI, Identity Server üzerinden kimlik doğrulaması yapar.
- Client credentials (client_id + client_secret) SmartMessage tarafından müşteriye sealed envelope ile teslim edilir. Tipik grant types: `password`, `client_credentials`, `authorization_code` (UI için).
- Access token lifetime: 1 saat (refresh token ile yenilenir).

### 6.2 Rate limits & Quotas

- API Gateway üzerinde IP-başı varsayılan rate-limit: `500 req/dk` (müşteri talebine göre revize edilir).
- SMS / email gönderim kotaları ayrı SMP iş kurallarında tanımlı.

### 6.3 S3 / CDN

- S3 API endpoint (dahili erişim): `http://<SeaweedFS>:8333` — public erişim `https://smp-cdn.<customer-domain>` reverse-proxy üzerinden.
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

Platform canlıya alındıktan sonra kullanıma hazır olması için Müşteri tarafından tamamlanması gereken adımlar:

### 8.1 Public DNS kayıtları

Müşteri, domain yöneticisi (registrar / DNS sağlayıcı) üzerinde aşağıdaki kayıtları oluşturur. Tümü **API Gateway Public NAT** IP'sine yönlendirilmelidir (SmartMessage tarafından imza sonrası paylaşılır).

| Tip | Hostname | Hedef | Amaç |
|-----|----------|-------|------|
| A / CNAME | `smp-api.<customer-domain>` | APGW Public NAT | SMP REST API (içinde `/identity/*` OIDC) |
| A / CNAME | `smp-app.<customer-domain>` | APGW Public NAT | SMP Web UI (Platform UI) |
| A / CNAME | `smp-cdn.<customer-domain>` | APGW Public NAT | Media / CDN (SeaweedFS S3) |
| A / CNAME | `smp-r.<customer-domain>` | APGW Public NAT | Campaign click / open tracking |

**Alternatif:** Tek bir wildcard `*.<customer-domain>` kaydı da kabul edilir (tüm `smp-*` prefix'leri otomatik kapsar).

**Doğrulama:** DNS propagasyonundan sonra `dig smp-api.<customer-domain>` → APGW NAT IP döndürmeli. TTL 300-3600 arası önerilir (ilk kurulumda hızlı değişim için).

### 8.2 Wildcard TLS sertifikası

Müşteri, **publicly-trusted** (Let's Encrypt, DigiCert, GlobalSign vb.) bir wildcard TLS sertifikası sağlar:
- **CN / SAN:** `*.<customer-domain>` (en az; gerekirse apex `<customer-domain>` da dahil edilebilir)
- **Format:** PEM
- **Teslim edilecek dosyalar:**
  1. `wildcard.<customer-domain>.crt` — full certificate chain (server cert + intermediate)
  2. `wildcard.<customer-domain>.key` — private key
  3. `wildcard.<customer-domain>.ca.crt` — issuing CA bundle (isteğe bağlı, chain'in ayrılmış versiyonu)
- **Şifreli teslim:** sealed envelope, 1Password team vault veya GPG-encrypted email
- **Geçerlilik süresi:** en az 90 gün (otomatik yenileme planı önerilir — ACME destekliyorsa SmartMessage tarafında otomasyon kurulabilir)

Sertifika teslim edildikten sonra SmartMessage 1 iş günü içinde API Gateway'e uygular ve `https://smp-api.<customer-domain>` gibi URL'ler canlıya alınır.

### 8.3 Public NAT / Firewall (inbound)

Müşteri network tarafında, Internet'ten gelen trafiği **API Gateway VIP'ine** (iç IP: `10.12.9.50`) yönlendiren bir Public NAT + firewall kuralı tanımlar:

| Kaynak | Hedef | Port | Protokol |
|--------|-------|------|----------|
| Internet (0.0.0.0/0) | APGW Public IP | 443 | TCP (HTTPS) |
| Internet (opsiyonel — HTTP→HTTPS redirect için) | APGW Public IP | 80 | TCP (HTTP) |

> 443 dışındaki portlar kapalı olmalı. SSH / SMTP / management portları sadece VPN veya allowlisted IP'den erişilebilir.

### 8.4 Outbound firewall (internal subnet)

PROD subnet'inin (`192.168.74.0/24`) dışarı çıkabilmesi için egress izin verilmesi gereken hedefler:

| Protokol / Port | Hedef | Kullanım |
|-----------------|-------|----------|
| UDP/53 | DNS sağlayıcı | Name resolution |
| UDP/123 | NTP sunucu | Zaman senkronu (Chrony) |
| TCP/443 | Container registry + OS mirrors | `registry.gitlab.com`, `rpm-mirror.bulutistan`, upstream Rocky/EPEL |
| TCP/587 veya TCP/25 | Customer SMTP relay | Sadece Customer MTA scope'ta ise (SMS/email outbound) |

> Allowlist yaklaşımı önerilir — geniş 0.0.0.0/0 egress yerine whitelisted hedefler.

### 8.5 VPN erişimi (yönetim)

Müşteri, SmartMessage DevOps ekibi için yönetim erişimi sağlar:
- **VPN:** SSL VPN veya IPSec (Customer tarafında provision edilir)
- **Erişim alanı:** PROD + DMZ subnet'leri (`192.168.74.0/24` + `10.12.9.0/24`)
- **Whitelist:** SmartMessage IP bloğu / VPN gateway public IP'si
- **Kullanıcı sayısı:** en az 5 eş zamanlı operator (rotation + on-call için)

### 8.6 Müşteri onayı / imza

- Delivery report imzalı olarak iki tarafa iade edilir
- Açık maddeler (DNS, TLS, VPN) tamamlanana kadar "pending" olarak takip edilir
- Tamamlandığında SmartMessage canlı go-live fit-gap testi yapar ve üretim trafiği açılır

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
