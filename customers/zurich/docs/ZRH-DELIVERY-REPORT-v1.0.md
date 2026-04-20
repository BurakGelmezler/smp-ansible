# SmartMessage Platform — Delivery Report

**Customer:** Zurich
**Deployment:** PROD
**Data Center:** Bulutistan
**Report Version:** 1.1
**Report Date:** 2026-04-20
**Prepared by:** SmartMessage DevOps Team

---

## 1. Executive Summary

The SmartMessage Platform (SMP) has been successfully deployed in the Customer's production data center. The delivery covers full-stack infrastructure (Kubernetes cluster, HA data layer, TLS PKI, centralized logging / monitoring / tracing, cluster management UI) and the SMP application suite (REST API services, background workers, Web UI).

All components are operational and reachable through the Customer-side API Gateway VIP. Public DNS and wildcard TLS certificate provisioning remain as Customer action items listed in **Section 8**.

| Category | Status |
|---------|--------|
| Kubernetes cluster | ✅ Operational (6 nodes, HA — 3 control-plane + 3 worker) |
| Cluster storage (Longhorn) | ✅ Operational (distributed block, 3 replicas, default SC) |
| Data layer (HA) | ✅ Operational (PG / Mongo / Redis / RabbitMQ / etcd) |
| TLS PKI (HashiCorp Vault) | ✅ Operational (Root + Intermediate CA) |
| Observability stack | ✅ Operational (Logs / Metrics / Traces / Uptime) |
| Cluster management (Rancher) | ✅ Operational |
| SMP platform services | ✅ Deployed |
| Public DNS & TLS wildcard | ⏳ Pending Customer |

---

## 2. Network Topology

```
                         Internet
                             |
                 [Customer Public DNS]
                  smp.<customer-domain>
                             |
                       +----------+
                       |   NAT    |
                       +-----+----+
                             |
                     10.12.9.50 (VIP)
           +------------------+--------------------+
           |                                       |
      APGW Node 1                             APGW Node 2
    10.12.9.10 (active)                   10.12.9.11 (passive)
           |                                       |
           +-------- keepalived A/P ---------------+
                             |
                             v
         +-----------------------------------------+
         |    KUBERNETES CLUSTER (RKE2)            |
         |    Control-plane VIP: 192.168.74.50     |
         |                                         |
         |    3 x control-plane nodes (etcd HA)    |
         |    3 x worker nodes                     |
         |    Storage: Longhorn (3 replicas)       |
         |                                         |
         |    Namespaces:                          |
         |    - cattle-system    (Rancher)         |
         |    - smp-secret       (Vault HA)        |
         |    - smp-observability (monitoring)     |
         |    - smp-ingress      (internal LB)     |
         |    - smp-api / smp-worker / smp-ui      |
         +-----------------------------------------+
                             |
          +------------------+-------------------+
          |                                      |
    +--------------+                  +-----------------+
    |  Data Layer  |                  |  Object Storage |
    |  (15 VMs)    |                  |  SeaweedFS      |
    |              |                  |  (S3-compatible)|
    | PostgreSQL 3 |                  +-----------------+
    | MongoDB    3 |
    | Redis      3 |
    | RabbitMQ   3 |
    | etcd       3 |
    +--------------+
```

### Subnet Allocation

| Zone | CIDR | Purpose |
|------|------|---------|
| DMZ | `10.12.9.0/24` | API Gateway (public-facing via Customer NAT) |
| PROD | `192.168.74.0/24` | Internal servers (K8s, data layer, NFS, object storage) |
| Kubernetes Pod network | `10.42.0.0/16` | Inter-pod communication (internal) |
| Kubernetes Service network | `10.43.0.0/16` | ClusterIP service range (internal) |

---

## 3. Infrastructure Inventory

### 3.1 Resource Summary

| Metric | Value |
|--------|-------|
| Total virtual machines | 23 |
| Total vCPU | 268 |
| Total memory | 960 GB |
| Total OS disk | ~870 GB |
| Total data disk (`/mnt/data`) | ~4.6 TB |
| Operating system | Rocky Linux 9.7 |

### 3.2 Kubernetes Cluster (6 nodes)

| Component | Quantity | Sizing (each) |
|-----------|----------|---------------|
| API Gateway (DMZ, keepalived A/P) | 2 | 4 vCPU / 8 GB / 97 GB |
| Control-plane nodes (etcd HA) | 3 | 8 vCPU / 32 GB / 97 GB |
| Worker nodes | 3 | 32 vCPU / 128 GB / 196 GB |

Kubernetes distribution: **RKE2 v1.35.3** (production-grade, CIS-hardened).
Control-plane HA via **kube-vip** (VIP `192.168.74.50`, ARP L2).
Persistent storage: **Longhorn v1.9.1** (distributed block, 3 replicas, default `StorageClass`).
Cluster networking: Canal CNI (bootstrap); planned migration to **Cilium + Hubble** aligned with dev environment.

### 3.3 Data Layer (external to Kubernetes)

| Service | Topology | Nodes |
|---------|----------|-------|
| PostgreSQL (Patroni) | 1 primary + 2 replicas, automatic failover | 3 |
| MongoDB | 3-node replica set (smp-rs-prod) | 3 |
| Redis Sentinel | 1 master + 2 slaves, 3 sentinels (smp-redis) | 3 |
| RabbitMQ | 3-node clustered, HA queues (smp-rmq-prod) | 3 |
| etcd (Patroni DCS) | 3-node cluster | 3 |
| SeaweedFS (S3 object storage) | all-in-one | 1 |

> Kubernetes persistent volumes are served by the in-cluster Longhorn storage (§3.2), so no dedicated NFS VM is required.

All data-layer services front a centralized **HAProxy** inside the cluster (`smp-ingress` namespace) so that applications connect through a single, HA-aware endpoint rather than individual VM IPs.

---

## 4. Platform Services Deployed

### 4.1 SMP Application Suite

| Namespace | Services |
|-----------|----------|
| `smp-api` | Audience, Campaign, Campaign Router, Common, Content Builder, Event Action, Identity Server, Journey Builder, OTP, Permission, Recipient Source — **11 REST API services** |
| `smp-worker` | Audience (contact batch / segmentation), Campaign (back-office / compiler / exporter / scheduler / sender / XSMTP listener), Common, Event Action, GSM Reporter, OTP, Permission (import / IYS) — **14 background workers** |
| `smp-ui` | Platform UI, Router UI — **2 web UIs** |

> The Conversation module and the legacy Journey-Builder (Java engine) worker are out of scope for this Zurich deployment.

### 4.2 Supporting Platform

| Service | Purpose | Namespace |
|---------|---------|-----------|
| HashiCorp Vault (HA) | TLS certificate issuance (PKI) + secret management | `smp-secret` |
| HAProxy | Internal load balancer for PostgreSQL Patroni + RabbitMQ | `smp-ingress` |
| Elastic Stack (Elasticsearch + Kibana) | Centralized logging, APM (application performance monitoring), uptime / synthetics | `smp-observability` |
| Prometheus + Grafana + Alertmanager | Metrics collection, dashboards, alerting | `smp-observability` |
| Jaeger | Distributed tracing UI | `smp-observability` |
| OpenTelemetry Collector | Trace / metric / log pipeline | `smp-observability` |
| Rancher | Cluster management web UI | `cattle-system` |
| cert-manager | Automated certificate lifecycle | `cattle-system` |

---

## 5. Security Posture

- **TLS everywhere:** internal service-to-service communication uses X.509 certificates issued by a dedicated internal PKI (HashiCorp Vault Intermediate CA). Certificates are short-lived (90 days) and rotated automatically by configuration management.
- **Credential management:** application secrets (database passwords, API keys, certificates) are stored in Vault and retrieved by pods at runtime. No long-lived secrets in Git.
- **SSH access:** break-glass root access uses per-VM unique passwords (stored encrypted). Day-to-day administration uses a dedicated non-root user with SSH-key-only authentication and scoped sudo rights.
- **Vault HA:** 3-node Raft cluster, Shamir seal with 5 keys (threshold 3). Keys held by SmartMessage DevOps custodians; Customer can request hand-over at project close.
- **Image registry:** private GitLab registry with deploy-token-scoped credentials injected into the cluster as Kubernetes `imagePullSecret`.
- **Network:** API Gateway is the only component exposed to the Customer public NAT. All other services are on the internal `192.168.74.0/24` subnet and reachable only through the VPN / gateway.

---

## 6. Observability Access

All observability endpoints are reachable from the Customer internal network (through VPN) via any worker node IP or the cluster VIP `192.168.74.50`.

| Service | Purpose | Port |
|---------|---------|------|
| Grafana | Metrics dashboards | `32080` |
| Prometheus | Raw metrics | `31777` |
| Kibana | Logs + APM + Uptime + Synthetics | `30602` |
| Elasticsearch | Log storage (https) | `30909` |
| Jaeger UI | Distributed tracing | `31388` |
| APM Server | Application performance data ingest | `31200` |
| OTel Collector | OpenTelemetry gRPC / HTTP | `32417 / 32418` |

Credentials and additional URLs are provided separately in a sealed credentials envelope at project hand-over.

---

## 7. Cluster Management

- **Rancher UI:** reachable on port `31843` — provides a graphical view of cluster state, workloads, logs, events, role-based access control, and cluster topology.
- **Kubernetes API:** reachable on port `6443` over the control-plane VIP — for `kubectl` / `helm` administration.
- **Cluster administration is provided to the Customer** through a `kubeconfig` file delivered at project hand-over. Customer administrator onboarding (RBAC / SSO) is scheduled as a post-delivery activity.

---

## 8. Customer Action Items (open at report date)

### 8.1 Public DNS records
Customer to create the following DNS records pointing to the API Gateway public NAT address:

| Record | Hostname | Purpose |
|--------|----------|---------|
| A / CNAME | `api.<customer-domain>` | SMP REST API (includes Identity `/identity/*` paths — no separate OIDC subdomain) |
| A / CNAME | `app.<customer-domain>` | SMP Web UI |
| A / CNAME | `cdn.<customer-domain>` | Media / CDN endpoint |
| A / CNAME | `r.<customer-domain>` | Campaign click / open tracking |

A wildcard record (`*.<customer-domain>`) is also acceptable.

### 8.2 Wildcard TLS certificate
Customer to provide a publicly-trusted wildcard TLS certificate for `*.<customer-domain>` (PEM format, full chain + private key + issuing CA). Once provided, SmartMessage will apply it to the API Gateway within 1 business day.

### 8.3 SMTP / MTA (optional)
If SMS/email delivery via Customer's own MTA is required, additional public DNS records (MX, SPF, DKIM, DMARC) are required. Not part of the current scope; can be added on request.

### 8.4 Firewall whitelist
Customer outbound firewall should allow the following egress from the PROD subnet (`192.168.74.0/24`):
- DNS (UDP / 53) → `1.1.1.1`, `8.8.8.8`
- NTP (UDP / 123) → public pool
- HTTPS (TCP / 443) → container registry (GitLab), OS package mirrors
- SMTP (TCP / 25 or 587) → Customer's SMTP relay (only if MTA in scope)

---

## 9. Support Model

- **Business hours support:** SmartMessage DevOps team, via Customer support portal, during Customer working hours (Customer time zone).
- **On-call escalation:** for P1 (service outage) incidents outside of business hours, per the signed SLA.
- **Change management:** infrastructure changes are tracked in SmartMessage's GitLab (GitOps model). All changes are reviewed and approved by a SmartMessage senior engineer before being applied to the Customer environment.

---

## 10. Hand-over Artefacts

The following items are delivered at project hand-over:

| Artefact | Format | Delivery |
|----------|--------|----------|
| Kubernetes `kubeconfig` (read-only + admin variants) | Text file | Sealed envelope |
| Sealed credentials envelope (Vault keys, DB admin, Rancher bootstrap) | Printed + digital (encrypted ZIP) | Sealed envelope |
| Runbook: backup / restore / disaster recovery | PDF | Email |
| Runbook: certificate rotation | PDF | Email |
| Runbook: scaling procedures | PDF | Email |
| Network topology diagram (Visio + PDF) | File | Email |
| This delivery report | PDF | Email |

---

## 11. Acceptance Criteria (proposed)

The delivery is considered accepted when:

1. All services in **Section 4** respond to health checks ✅
2. A test campaign can be created, scheduled, and dispatched via the SMP Platform UI ⏳ *(pending public DNS / TLS)*
3. Logs from a test campaign are visible in Kibana ✅
4. Metrics from a test campaign are visible in Grafana ✅
5. Distributed traces are visible in Jaeger ✅
6. Customer administrator can log in to Rancher and view cluster state ✅
7. Customer receives the hand-over artefacts listed in **Section 10** ⏳

---

*This report contains no secrets, passwords, or sensitive connection strings. Technical operators receive a separate privileged document (`ZRH-ACCESS-v1.0.md`) under internal access control.*

---

## Revision History

| Version | Date | Notes |
|---------|------|-------|
| 1.0 | 2026-04-18 | Initial delivery — 5 K8s nodes, NFS-backed PVCs, 24 VMs. |
| 1.1 | 2026-04-20 | Control-plane scaled to 3 (kubm-03 added); persistent storage migrated from NFS to Longhorn (NFS VMs decommissioned); Conversation module + legacy Java engine worker removed; service counts updated. |
