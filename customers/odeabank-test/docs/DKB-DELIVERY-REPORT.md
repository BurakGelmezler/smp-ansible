# SmartMessage Platform — Delivery Report

**Customer:** Dünya Katılım Bankası
**Deployment:** PROD
**Rendered:** 2026-07-22T07:42:16Z
**Prepared by:** SmartMessage DevOps Team

---

## 1. Executive Summary

The SmartMessage Platform (SMP) is being deployed onto the Customer's existing OpenShift cluster (pre-provisioned and managed by the Customer). The delivery covers the data layer (basic/single-instance, no HA clustering in this phase), TLS PKI, centralised observability, and the SMP application suite (REST APIs, background workers, Web UI), all installed via GitOps (ArgoCD) on top of the Customer-provided cluster.

Public DNS and the wildcard TLS certificate remain as Customer action items — see **§8**.

| Category | Status |
|----------|--------|
| Kubernetes cluster (OpenShift) | ℹ️ Pre-existing, Customer-provided and managed — not part of this delivery |
| Cluster networking / ingress | ℹ️ Customer-managed (ingress-nginx, confirmed annotation-compatible) |
| Cluster storage | ℹ️ Customer-managed (OpenShift default StorageClass) |
| Data layer (basic — single instance, no HA in this phase) | ✅ MongoDB × 1, Redis × 1, RabbitMQ × 1, MSSQL × 1 (external Customer server) |
| Object storage | ✅ SeaweedFS × 1 (S3, single node) |
| Big data | ✅ Spark × 1 (single node) |
| API Gateway | ✅ Nginx × 1 (single VM, no HA/keepalived in this phase) |
| TLS PKI | ✅ HashiCorp Vault (Root + Intermediate CA) — deployment pending, see §10 |
| Observability | ✅ Elastic stack + Prometheus/Grafana + Jaeger + APM + OpenTelemetry |
| GitOps (continuous delivery) | ✅ ArgoCD |
| SMP platform services | ✅ Deployed |
| Public DNS & wildcard TLS | ⏳ Pending Customer (§8) |

---

## 2. Network Topology

```
                 Internet
                    |
             [Customer NAT / DNS]
                    |
              API Gateway VM (single, no HA)
                    |
                    v
  +-----------------------------------------+
  |    OPENSHIFT CLUSTER                     |
  |    Pre-existing — provisioned and        |
  |    managed by the Customer. SmartMessage |
  |    deploys the SMP application stack     |
  |    onto it via ArgoCD (GitOps); does NOT |
  |    manage the cluster itself.            |
  |    Ingress: ingress-nginx (Customer-run) |
  +-----------------------------------------+
                    |
                    v
       +------------+------------+------------+
       |                         |             |
  Data Layer (4 VMs)      Object Storage   Big Data
  MongoDB, Redis,         SeaweedFS (S3)   Spark (1 VM)
  RabbitMQ (1 each)       (1 VM)
  + MSSQL (external,
    Customer-provided)
```

### Subnet Allocation

| Zone | CIDR | Purpose |
|------|------|---------|
| OpenShift pod / service network | TODO — Customer-managed, outside SmartMessage scope | Inter-pod / ClusterIP networking inside the Customer's OpenShift cluster |

---

## 3. Resource Summary

| Metric | Value |
|--------|-------|
| Total VMs managed by SmartMessage ansible | 6 (Mongo, Redis, RabbitMQ, SeaweedFS, Spark, APGW — 1 each) |
| Kubernetes nodes managed by SmartMessage | 0 — OpenShift is Customer-provided/managed |
| External Customer-provided servers referenced | 1 (MSSQL) |
| Operating system (SmartMessage-managed VMs) | Rocky Linux 9.7 |

---

## 4. Platform Services Deployed

| Namespace | Services |
|-----------|----------|
| `smp-api` | REST APIs (Audience, Campaign, Campaign Router, Common, Content Builder, Event Action, Identity Server, Journey Builder, OTP, Permission, Recipient Source) |
| `smp-worker` | Background workers (Audience, Campaign, Common, Event Action, GSM Reporter, OTP, Permission) |
| `smp-ui` | Platform UI + Router UI |
| `smp-secret` | HashiCorp Vault HA (PKI + secrets) |
| `smp-observability` | Elasticsearch, Kibana, APM, Prometheus, Grafana, Jaeger, OpenTelemetry |
| `smp-delivery` | ArgoCD (GitOps — app-of-apps syncs the SMP stack from git onto the Customer's OpenShift cluster) |

> Namespaces present in the RKE2-based reference deployment but **not applicable
> here** (Customer-managed OpenShift, no HAProxy VM-LB, no Rancher/Longhorn):
> `smp-ingress` (HAProxy), `cattle-system` (Rancher), `longhorn-system` (Longhorn),
> `kube-system` (RKE2 + Cilium + Hubble).

---

## 5. Security Posture

- **TLS everywhere** — internal service-to-service communication uses X.509 certs issued by an internal CA (HashiCorp Vault Intermediate CA). Certs auto-rotate.
- **Credential management** — every password is generated at install time and stored in Vault KV (`smp/prod/*`). No passwords live in git.
- **SSH access** — per-VM unique root passwords (ansible-vault encrypted); day-to-day administration uses the `thor` non-root user with SSH-key auth and scoped `sudo`.
- **Vault HA** — 3-node Raft cluster, Shamir seal (5 keys / threshold 3).
- **GitOps audit trail** — ArgoCD records every sync and every desired-state change as a git commit (human-reviewable).

---

## 6. Application Access Endpoints

The following URLs become available to end users once the Customer has completed the DNS and TLS action items in §8. All traffic is terminated at the API Gateway with the wildcard TLS certificate.

| Service | Public URL | Purpose |
|---------|------------|---------|
| SMP REST API | `https://smp-api.<customer-domain>` | All platform API calls (Campaign, Audience, Content Builder, Journey Builder, etc.) |
| Identity / OIDC | `https://smp-api.<customer-domain>/identity` | OAuth2 / OpenID Connect authority. Discovery: `/identity/.well-known/openid-configuration` |
| API Reference (Swagger) | `https://smp-api.<customer-domain>/common/swagger/index.html` | Interactive API browser |
| Platform UI | `https://smp-app.<customer-domain>/ui/account/login` | SMP Web UI (backoffice) |
| Router UI | `https://smp-r.<customer-domain>/router` | Campaign router admin |
| CDN / Media | `https://smp-cdn.<customer-domain>` | Public media assets (backed by SeaweedFS S3) |
| Click / Open Tracking | `https://smp-r.<customer-domain>/t/<campaign-id>` | Email / SMS campaign tracking links |

### 6.1 Authentication

- **OAuth 2.0 / OpenID Connect** (Authority: `https://smp-api.<customer-domain>/identity`).
- Both API and UI authenticate users against the Identity Server.
- Client credentials (`client_id` + `client_secret`) are delivered to the Customer in a sealed envelope after signature. Supported grant types: `password`, `client_credentials`, `authorization_code` (for the UI).
- Access token lifetime: 1 hour (refreshed with refresh tokens).

### 6.2 Rate Limits & Quotas

- Default API Gateway rate limit: **500 requests per minute per source IP** (adjustable on request).
- SMS / email sending quotas are governed by the SMP business rules layer.

### 6.3 S3 / CDN

- Internal S3 endpoint: `http://<seaweedfs-internal>:8333` — public access is published as `https://smp-cdn.<customer-domain>` through the API Gateway reverse proxy.
- Bucket name + access key + secret key are delivered to the Customer in a sealed envelope. The IAM scope is limited to the `cdn/` path (not full admin).

---

## 7. Observability Access

All dashboards are reachable from the Customer internal network via VIP `?`.

| Service | Port | URL |
|---------|------|-----|
| Grafana | 32080 | `http://?:32080` |
| Prometheus | 31777 | `http://?:31777` |
| Kibana | 30602 | `http://?:30602` |
| Elasticsearch | 30909 | `http://?:30909` |
| Jaeger UI | 31388 | `http://?:31388` |
| APM Server | 31200 | `http://?:31200` |
| ArgoCD | 31180 | `http://?:31180` |

> TODO: on OpenShift these may be exposed as Routes rather than NodePorts —
> confirm the actual access pattern with the Customer's OpenShift admin once
> the observability stack is deployed. Rancher and Longhorn are not part of
> this delivery (OpenShift is Customer-managed, not RKE2/Rancher-provisioned).

### 7.1 Metric Coverage — Host Exporters

Host-side Prometheus exporters are installed by sm.ansible on every data-layer VM. In-cluster Prometheus scrapes them via `additionalScrapeConfigs` (GitOps-managed in smp-helm `customers/dkb/values/kube-prometheus.yaml`).

| Host grubu | Exporter | Port | Metric örnekleri |
|---|---|---|---|
| All VMs | node_exporter | 9100 | CPU, mem, disk, network, filesystem |
| MongoDB | mongodb_exporter | 9216 | `mongodb_up`, oplog lag, connections |
| Redis | redis_exporter | 9121 | `redis_up`, memory, keyspace, replication |
| RabbitMQ | rabbitmq_prometheus plugin | 15692 | queue depth, connections, messages in/out |
| MSSQL | mssql_exporter | TODO | `mssql_up`, connections, query stats (harici sunucu — erişim/firewall teyit edilmeli) |
| Nginx (APGW) | nginx stub_status (exporter) | 9113 | connections, requests, bandwidth |
| SeaweedFS | master/volume/filer/s3 `-metricsPort` | 9321–9324 | volume ops, filer latency, S3 calls |

### 7.2 Grafana Dashboards

kube-prometheus-stack default dashboards (Kubernetes resources, nodes, pods, API server, kubelet) + customer-specific panels (MongoDB, Redis, RabbitMQ, MSSQL, SeaweedFS, SMP API/Worker business metrics — all single-instance/basic-mode, no HA/cluster panels needed) are provisioned to Grafana via ConfigMap (`grafana_dashboard=1` label).

Credentials are provided in a sealed envelope at project hand-over and can be refreshed from Vault KV / K8s Secrets at any time (see `DKB-ACCESS.md` in the operator bundle).

---

## 8. Customer Action Items

Items below must be completed by the Customer before the platform can be published to end users. SmartMessage will begin the go-live fit-gap test as soon as these are done.

### 8.1 Public DNS records

The Customer creates the following records on the authoritative DNS provider for `<customer-domain>`. All records point at the **API Gateway public NAT** IP (shared by SmartMessage after signature).

| Type | Hostname | Target | Purpose |
|------|----------|--------|---------|
| A / CNAME | `smp-api.<customer-domain>` | APGW public NAT | SMP REST API (includes `/identity/*` OIDC) |
| A / CNAME | `smp-app.<customer-domain>` | APGW public NAT | SMP Web UI (Platform UI) |
| A / CNAME | `smp-cdn.<customer-domain>` | APGW public NAT | Media / CDN (SeaweedFS S3) |
| A / CNAME | `smp-r.<customer-domain>` | APGW public NAT | Campaign click / open tracking |

**Alternative:** A single wildcard record `*.<customer-domain>` is acceptable (it covers every `smp-*` prefix).

**Verification:** After DNS propagation, `dig smp-api.<customer-domain>` must return the APGW NAT IP. A TTL between 300 and 3600 seconds is recommended (short TTLs during initial cut-over, then raise).

### 8.2 Wildcard TLS certificate

The Customer provides a **publicly-trusted** wildcard TLS certificate (Let's Encrypt, DigiCert, GlobalSign or any commercial CA):
- **CN / SAN:** `*.<customer-domain>` (at minimum; the apex `<customer-domain>` may also be included).
- **Format:** PEM.
- **Files to deliver:**
  1. `wildcard.<customer-domain>.crt` — full chain (server cert + intermediate).
  2. `wildcard.<customer-domain>.key` — private key.
  3. `wildcard.<customer-domain>.ca.crt` — issuing CA bundle (optional — split from the chain).
- **Secure delivery channel:** sealed envelope, 1Password team vault, or GPG-encrypted email.
- **Validity:** at least 90 days. An auto-renewal plan is recommended; if the CA supports ACME, SmartMessage can automate renewal on the gateway.

After the certificate is delivered SmartMessage applies it to the API Gateway within one business day and brings the public URLs online.

### 8.3 Public NAT / Inbound firewall

On the Customer network side, configure the public NAT / Virtual Server (FortiGate, Palo Alto, F5, etc.) so that Internet traffic reaches the **API Gateway VIP** (APGW internal VIP) at the listed backend ports.

**Web traffic — passthrough** (NAT keeps the same port):

| Source | Public Port | Backend (APGW) Port | Protocol | Purpose |
|--------|-------------|---------------------|----------|---------|
| Internet (0.0.0.0/0) | 443 | 443 | TCP (HTTPS) | API + UI (TLS-terminated at APGW) |
| Internet (optional, HTTP→HTTPS redirect) | 80 | 80 | TCP (HTTP) | UI HTTPS upgrade redirect |

**SMTP listener — port translation** (NAT rewrites the port; SMP Kubernetes runs an in-cluster outbound MTA that already binds the well-known SMTP ports on every worker, so the SMP inbound listener uses dedicated NodePort numbers — the customer NAT translates 25/465/587 to those NodePorts):

| Source | Public Port | Backend (APGW) Port | Protocol | Purpose |
|--------|-------------|---------------------|----------|---------|
| Internet (0.0.0.0/0) | 25 | **30806** | TCP (SMTP) | Inbound bounces / DSN / external relay-back to xSMTPListener |
| Internet (0.0.0.0/0) | 465 | **30816** | TCP (SMTPS, implicit TLS) | SMTP API submission (TLS-wrapped) |
| Internet (0.0.0.0/0) | 587 | **30815** | TCP (SMTP Submission, STARTTLS) | SMTP API submission (STARTTLS) |

> **Why the SMTP port translation?** The Kubernetes worker nodes already run the SMP outbound mail engine (KumoMTA) on port 25/hostNetwork. The inbound listener (`smp-campaign-wrk-xsmtplistener`) is therefore exposed via Kubernetes NodePorts in the 30000-32767 range. The single rewrite at the customer-edge firewall keeps the public protocol-standard ports (`25/465/587`) for senders while sidestepping the host-port collision inside the cluster. The same numbers (`30806/30816/30815`) flow end-to-end from the customer firewall through the API Gateway Nginx stream proxy to the cluster.

**Standard customer-side spec — short form (paste this into the firewall change request):**

```
Public IP <APGW NAT IP>      ──TCP/80   ─→  APGW VIP <internal>:80      (passthrough)
Public IP <APGW NAT IP>      ──TCP/443  ─→  APGW VIP <internal>:443     (passthrough)
Public IP <APGW NAT IP>      ──TCP/25   ─→  APGW VIP <internal>:30806   (port-translate 25 → 30806)
Public IP <APGW NAT IP>      ──TCP/465  ─→  APGW VIP <internal>:30816   (port-translate 465 → 30816)
Public IP <APGW NAT IP>      ──TCP/587  ─→  APGW VIP <internal>:30815   (port-translate 587 → 30815)
```

> Keep every other port closed on the public IP. SSH and management ports must only be reachable via VPN or an explicit allow list (see §8.5).
>
> Internal routing requirement: the APGW VMs (DMZ subnet) must have L3 reachability to the Kubernetes service VIP subnet on TCP `80, 443, 30806, 30816, 30815`. ICMP is recommended but not required.

### 8.4 Outbound firewall (internal subnet)

The internal PROD subnet needs egress to the following destinations:

| Protocol / Port | Destination | Purpose |
|-----------------|-------------|---------|
| UDP/53 | DNS provider | Name resolution |
| UDP/123 | NTP server | Time sync (Chrony) |
| TCP/443 | Container registry + OS mirrors | `ghcr.io` (smartmessage GHCR), internal rpm mirror, upstream Rocky/EPEL |
| TCP/587 or TCP/25 | Customer SMTP relay | Only if the Customer MTA is in scope for outbound email/SMS |

> An allow-list policy is recommended — avoid a wide `0.0.0.0/0` egress in favour of whitelisted destinations.

### 8.5 Outbound MTA — only if SMP MTA is deployed

**This section is informational** — SMP MTA is **not** part of this deployment. Outbound email/SMS uses the Customer's existing MTA (see §8.4 row "Customer SMTP relay"). Skip this section unless SMP MTA is enabled later.

The SMP MTA (KumoMTA) is the in-cluster outbound mail engine. It runs as a DaemonSet on dedicated worker nodes (label `role=mta`), uses `hostNetwork: true`, and binds local port `25`. The **inbound** SMTP listener (`smp-campaign-wrk-xsmtplistener` — see §8.3) is a separate service: different port, different direction, no conflict.

Customer DC requirements for SMP MTA outbound mail:

#### 8.5.1 Dedicated public IP block (egress)

SMTP IP reputation is per-IP. SmartMessage uses a dedicated `/24` (or larger) public IP block for outbound mail — assigned to the SMP MTA worker nodes via 1:1 NAT. The Customer provisions:

- **A `/24` (preferred) or `/28` block** of public IPv4 addresses, dedicated to SMP MTA outbound. **Not shared** with any other Customer system.
- **1:1 NAT** between each SMP MTA worker node (internal IP) and a public IP from this block (or a pool-NAT mapping if the egress controller supports per-message source-IP selection).
- **Reverse DNS (PTR)** records on every public IP, in the form `mtaN.<smp-mail-domain>` (e.g. `mta1.aka.sm`, `mta2.aka.sm` …). PTR is mandatory — Gmail / Outlook / Yahoo reject senders with missing or generic PTR.

#### 8.5.2 Outbound firewall

```
SMP MTA worker nodes (internal IPs)  ──TCP/25 (outbound)──→  Internet (0.0.0.0/0)
```

- TCP/25 is the **mandatory** outbound port for MTA-to-MTA delivery. Many cloud providers block TCP/25 by default — confirm with the Customer's network operations.
- TLS is opportunistic (KumoMTA tries STARTTLS first, falls back to plaintext per recipient policy). No certificate / key delivery is required for the egress side.

#### 8.5.3 Sender authentication (DNS records on `<smp-mail-domain>`)

The SMP MTA signs and authenticates outbound mail from a domain SmartMessage controls (default `aka.sm`, customer-specific subdomain available). The Customer authoritative DNS only needs the **bounce sub-domain** delegation if the Customer wants the bounce return-path on its own brand:

| Type | Hostname | Value | Required |
|------|----------|-------|----------|
| MX  | `b.<customer-mail-domain>` | `10 mx.aka.sm` (or Customer-provided MX) | ✅ |
| TXT (SPF) | `b.<customer-mail-domain>` | `v=spf1 ip4:<egress-block-1> ip4:<egress-block-2> -all` | ✅ |
| TXT (DKIM) | `default._domainkey.<customer-mail-domain>` | `v=DKIM1; k=rsa; p=<public-key>` | ✅ |
| TXT (DMARC) | `_dmarc.<customer-mail-domain>` | `v=DMARC1; p=quarantine; rua=mailto:dmarc@<customer-domain>` | ✅ |

The DKIM public key is generated during deployment and shared with the Customer in the same secure channel as the wildcard cert (§8.2).

#### 8.5.4 IP warm-up plan

Brand-new IPs have neutral / cold reputation. Sending too much traffic too early causes deferrals. The standard SMP warm-up plan:

| Day | Volume cap (per IP, per day) |
|-----|------------------------------|
| 1–7 | 50 → 5 000 (geometric ramp) |
| 8–30 | 5 000 → 50 000 |
| 31+ | unlimited (subject to ESP policy) |

This is enforced internally by KumoMTA's TSA (Traffic Shaping Automation). The Customer side has no action — it is a SmartMessage-managed runbook.

### 8.6 Management VPN

The Customer provides management access for the SmartMessage DevOps team:
- **VPN type:** SSL VPN or IPSec (Customer-provisioned).
- **Scope:** TODO — DKB PROD subnet + DMZ/APGW subnet (fill in once real network ranges are known; do NOT reuse another customer's CIDR).
- **Allowed source:** SmartMessage IP block or VPN gateway public IP (provided on request).
- **User slots:** at least 5 concurrent operators (rotation + on-call).

### 8.7 Sign-off & go-live

- Two-way signed delivery report returned to SmartMessage.
- Open items (DNS, TLS, NAT, VPN) tracked as "pending" until completed.
- When all items are green, SmartMessage executes a go-live fit-gap test and opens production traffic.

---

## 9. Support Model

- **Business-hours support** through the Customer support portal in the Customer time zone.
- **On-call escalation** for P1 outages per the signed SLA.
- **Change management** — every infrastructure change is tracked in SmartMessage GitLab (GitOps) and reviewed by a senior engineer before apply.

---

## 10. Hand-over Artefacts

| Artefact | Format |
|----------|--------|
| Sealed credentials envelope (Vault keys, DB admin, API client_id/secret, S3 keys) | Printed + digital (encrypted) |
| Backup / restore / DR runbook | PDF |
| Certificate rotation runbook | PDF |
| Scaling procedures runbook | PDF |
| Network topology diagram | Visio + PDF |
| This delivery report | PDF |

---

*This report contains no secrets or credentials. Operator access details are in the separate `DKB-ACCESS.md` document under internal access control.*
