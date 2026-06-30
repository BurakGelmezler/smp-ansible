# SmartMessage Platform — Delivery Report

**Customer:** Migros
**Deployment:** PROD
**Rendered:** 2026-06-30T18:19:23Z
**Prepared by:** SmartMessage DevOps Team

---

## 1. Executive Summary

The SmartMessage Platform (SMP) has been deployed in the Customer's data centre. The delivery covers the complete infrastructure stack (Kubernetes, HA data layer, TLS PKI, centralised observability, cluster management UI) and the SMP application suite (REST APIs, background workers, Web UI).

Public DNS and the wildcard TLS certificate remain as Customer action items — see **§8**.

> **Migros deployment is LIVE.** SMP **2.14.6** runs on **Azure AKS** (managed Kubernetes,
> cluster `aks-smart-message-prod-001`). Login works; all 19 modules are enabled for the
> admin account. Public hostnames: `smp-api` / `smp-app` / `smp-r` / `smp-cdn`.migrosduyuru.com.
> AKS internal ingress LB **10.33.45.11**; pod network `10.244.x`; worker IPs `10.33.45.7/9/10/12`.
> The data layer (Redis / RabbitMQ / MongoDB / Oracle) is **Customer-managed, on-prem** — SMP
> does not install it (the apps are wire-compatible).
>
> Because the cluster is AKS-managed, the generic table below (modelled on the SmartMessage
> RKE2 reference build) shows `RKE2`, `0 Kubernetes nodes`, `Rocky Linux 9.7` and
> `SeaweedFS × 0`; **these are template defaults and do not reflect the Migros AKS reality** —
> read this banner and §8.8 (Open Items) as authoritative.
>
> **Open items — [BEKLEMEDE / TBD]:**
> 1. **nginx API Gateway** — moving to **Azure** (Migros will provide new Azure VMs; nginx will
>    be rebuilt). VM IP/host = **Azure'dan sağlanacak — TBD**. ⚠ keepalived/VRRP does **not** work
>    on Azure (Azure blocks gratuitous-ARP/L2) → nginx HA on Azure uses an **Azure Standard Load
>    Balancer (L4 passthrough)**, not keepalived.
> 2. **Object storage / S3 (SeaweedFS)** — **BEKLEMEDE — henüz kurulmadı** (runs inside the
>    cluster; SMP installs it).
> 3. **Spark (datapipelines)** — **BEKLEMEDE — sonra gelecek** (runs inside the cluster; SMP installs it).

| Category | Status |
|----------|--------|
| Kubernetes cluster (Azure AKS managed) | ✅ LIVE — `aks-smart-message-prod-001` (AKS-managed nodes; table below shows `0` template-default) |
| nginx API Gateway | ⏳ **[BEKLEMEDE / TBD]** — moving to Azure (VM IPs TBD; HA = Azure Standard LB, not keepalived) |
| Object storage (SeaweedFS / S3) | ⏳ **[BEKLEMEDE]** — henüz kurulmadı (SMP installs, in-cluster) |
| Spark (datapipelines) | ⏳ **[BEKLEMEDE]** — sonra gelecek (SMP installs, in-cluster) |
| Kubernetes cluster (RKE2) | ✅ 0 nodes (0 control-plane + 0 worker) |
| Cluster networking | ✅ Cilium + Hubble |
| Cluster storage | ✅ Longhorn (distributed block, 3 replicas) |
| Data layer (HA) | ✅ PostgreSQL × 0, MongoDB × 3, Redis × 3, RabbitMQ × 3, etcd × 0 |
| Object storage | ✅ SeaweedFS × 0 (S3) |
| TLS PKI | ✅ HashiCorp Vault (Root + Intermediate CA) |
| Observability | ✅ Elastic stack + Prometheus/Grafana + Jaeger + APM + OpenTelemetry |
| Cluster management UI | ✅ Rancher |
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
              API Gateway VIP 
                    |
                    v
  +-----------------------------------------+
  |    KUBERNETES CLUSTER (RKE2)            |
  |    Control-plane VIP: ?     |
  |                                         |
  |    0 x control-plane nodes (etcd HA)   |
  |    0 x worker nodes                    |
  |    CNI: Cilium + Hubble                 |
  |    Storage: Longhorn (3 replicas)       |
  +-----------------------------------------+
                    |
                    v
       +------------+------------+
       |                         |
  Data Layer (9 VMs)      Object Storage (0 VMs)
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
| Total virtual machines | 13 |
| Kubernetes nodes | 0 |
| Data-layer VMs | 9 |
| Operating system | SMP-managed VMs: RHEL 9.4 EUS (openssl 3.0.7). Data layer = Customer-managed (OS on Customer side). _("Rocky Linux 9.7" above is a template default — not the Migros reality._) |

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

- **TLS everywhere** — internal service-to-service communication uses X.509 certs issued by an internal CA (HashiCorp Vault Intermediate CA). Certs auto-rotate.
- **Credential management** — every password is generated at install time and stored in Vault KV (`smp/prod/*`). No passwords live in git.
- **Rancher admin** — random password generated at install, stored in the `rancher-admin-password` K8s Secret (`cattle-system`).
- **SSH access** — per-VM unique root passwords (ansible-vault encrypted); day-to-day administration uses the `<TODO: Migros SSH servis hesabı (ca_svc_ansible) — erişim açılınca>` non-root user with SSH-key auth and scoped `sudo`.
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
| Rancher | 31443 (HTTPS) | `https://?:31443` |
| ArgoCD | 31180 | `http://?:31180` |
| Longhorn | 32088 | `http://?:32088` |

### 7.1 Metric Coverage — Host Exporters

Host-side Prometheus exporters are installed by sm.ansible on every data-layer VM. In-cluster Prometheus scrapes them via `additionalScrapeConfigs` (GitOps-managed in smp-helm `customers/mig/values/kube-prometheus.yaml`).

| Host grubu | Exporter | Port | Metric örnekleri |
|---|---|---|---|
| All VMs | node_exporter | 9100 | CPU, mem, disk, network, filesystem |
| Etcd | etcd built-in `/metrics` | 2379 | leader elections, raft proposals, DB size, fsync duration |
| PSQL | postgres_exporter | 9187 | `pg_up`, replication lag, connections, query stats |
| PSQL (Patroni) | Patroni built-in | 8008 | `patroni_primary`, `patroni_xlog_location` |
| MongoDB | mongodb_exporter | 9216 | `mongodb_up`, oplog lag, connections |
| Redis | redis_exporter | 9121 | `redis_up`, memory, keyspace, replication |
| RabbitMQ | rabbitmq_prometheus plugin | 15692 | queue depth, connections, messages in/out |
| Nginx (APGW) | nginx stub_status (exporter) | 9113 | connections, requests, bandwidth |
| SeaweedFS | master/volume/filer/s3 `-metricsPort` | 9321–9324 | volume ops, filer latency, S3 calls |

### 7.2 Grafana Dashboards

kube-prometheus-stack default dashboards (Kubernetes resources, nodes, pods, API server, etcd, kubelet) + customer-specific panels (Patroni, MongoDB RS, Redis Sentinel, RabbitMQ cluster, Longhorn capacity, SMP API/Worker business metrics) are provisioned to Grafana via ConfigMap (`grafana_dashboard=1` label).

Credentials are provided in a sealed envelope at project hand-over and can be refreshed from Vault KV / K8s Secrets at any time (see `MIG-ACCESS-v2.0.md` in the operator bundle).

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
- **Scope:** PROD subnet + DMZ subnet (`192.168.74.0/24` + `10.12.9.0/24`).
- **Allowed source:** SmartMessage IP block or VPN gateway public IP (provided on request).
- **User slots:** at least 5 concurrent operators (rotation + on-call).

### 8.7 Sign-off & go-live

- Two-way signed delivery report returned to SmartMessage.
- Open items (DNS, TLS, NAT, VPN) tracked as "pending" until completed.
- When all items are green, SmartMessage executes a go-live fit-gap test and opens production traffic.

### 8.8 Open Items — [BEKLEMEDE / TBD] (Migros)

> Manuel ek (generic template bu kalemleri ifade edemiyor). Migros LIVE durumu için
> bkz. §1 banner. Üç açık kalem:

| # | Item | Durum | Not |
|---|------|-------|-----|
| 1 | **nginx API Gateway** | **[BEKLEMEDE / TBD]** | Azure'a taşınıyor — Migros yeni Azure VM'leri sağlayacak, nginx yeniden kurulacak. VM IP/host = **Azure'dan sağlanacak — TBD**. ⚠ keepalived/VRRP **Azure'da çalışmaz** (gratuitous-ARP/L2 bloklu) → HA = **Azure Standard Load Balancer (L4 passthrough)**. DNS smp-{api,app,r,cdn}.migrosduyuru.com bu gateway'in Azure LB VIP'ine işaret edecek; gerçek DNS yokken test AKS CoreDNS-custom + client `/etc/hosts` → `10.33.45.11`. |
| 2 | **Object storage / S3 (SeaweedFS)** | **[BEKLEMEDE]** | Henüz kurulmadı. Cluster içinde çalışır, SMP kurar. §6.3 CDN/S3 ve §8.1 `smp-cdn` bu kurulumdan sonra aktiftir. |
| 3 | **Spark (datapipelines)** | **[BEKLEMEDE]** | Sonra gelecek. Cluster içinde çalışır, SMP kurar (archive / CDP / datapipelines batch). |

---

## 9. Support Model

- **Business-hours support** through the Customer support portal in the Customer time zone.
- **On-call escalation** for P1 outages per the signed SLA.
- **Change management** — every infrastructure change is tracked in SmartMessage GitLab (GitOps) and reviewed by a senior engineer before apply.

---

## 10. Hand-over Artefacts

| Artefact | Format |
|----------|--------|
| Kubernetes kubeconfig (read-only + admin variants) | Text file |
| Sealed credentials envelope (Vault keys, Rancher admin, DB admin, API client_id/secret, S3 keys) | Printed + digital (encrypted) |
| Backup / restore / DR runbook | PDF |
| Certificate rotation runbook | PDF |
| Scaling procedures runbook | PDF |
| Network topology diagram | Visio + PDF |
| This delivery report | PDF |

---

*This report contains no secrets or credentials. Operator access details are in the separate `MIG-ACCESS-v2.0.md` document under internal access control.*
