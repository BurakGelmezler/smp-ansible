# ZRH Environment — Access Reference

**Version:** 2.0 | **Tarih:** 2026-04-22 | **Ortam:** PROD | **Customer:** Zurich | **DC:** Bulutistan (Y)

> **Hand-maintained** — `customer-docs` role tarafından YAZILMAZ (bkz. `customers/legacy-prod/group_vars/all/main.yml` override).
> **VM envanteri + per-VM SSH root/thor parolaları + thor SSH key** için `ZRH-VM-INVENTORY-v2.0.md` dosyasına bakınız.
> Bu dosya **uygulama / servis credential'ları + operasyonel erişim** içindir.

---

## 0. Ansible-Vault Password

```
Password: mGJsZdccfP3A3JBC
File:     ~/.config/ansible/legacy-prod-vault-pass (operator makinesinde, chmod 600)
```

Edit any encrypted file:
```bash
ansible-vault view customers/legacy-prod/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/legacy-prod-vault-pass
```

---

## 1. Cluster Info

| Key | Value |
|-----|-------|
| Environment | PROD |
| Customer | Zurich |
| K8s Distribution | RKE2 v1.35.3+rke2r3 |
| Container Runtime | containerd 2.2.2-k3s1 (RKE2-bundled) |
| CNI | Cilium + Hubble v1.19.1 (helm deploy, eBPF, kubeProxy replaced) |
| Ingress | ingress-nginx (RKE2 embedded) |
| Storage | Longhorn 1.9.1 (default StorageClass `longhorn`) |
| OS | Rocky Linux 9.7 (Blue Onyx) |
| Kernel | 5.14.0-611.47.1.el9_7.x86_64 |
| Pod CIDR | `10.42.0.0/16` |
| Service CIDR | `10.43.0.0/16` |
| API Server | `https://192.168.74.50:6443` (kube-vip VIP) |
| Control-plane VIP | `192.168.74.50` (kube-vip, interface `ens33`) |
| API Gateway VIP | `10.12.9.50` (keepalived, DMZ) |
| Data-dir | `/mnt/data/rancher/rke2` (OS disk 37G yetersiz) |
| VLAN | PROD `192.168.74.0/24` + DMZ `10.12.9.0/24` |
| Kubeconfig | `~/.kube/zurich` (operator Mac) |

---

## 2. Nodes

> VM root/thor parolaları + per-VM spec detayları için `ZRH-VM-INVENTORY-v2.0.md §1-3`.

| VM | IP | Role | vCPU | RAM |
|----|-----|------|------|-----|
| ZRH-Y-KUBM-01 | 192.168.74.40 | control-plane,etcd | 8  | 32 GB |
| ZRH-Y-KUBM-02 | 192.168.74.16 | control-plane,etcd | 8  | 32 GB |
| ZRH-Y-KUBM-03 | 192.168.74.41 | control-plane,etcd | 8  | 32 GB |
| ZRH-Y-KUBW-01 | 192.168.74.17 | worker             | 32 | 128 GB |
| ZRH-Y-KUBW-02 | 192.168.74.18 | worker             | 32 | 128 GB |
| ZRH-Y-KUBW-03 | 192.168.74.19 | worker             | 32 | 128 GB |

**Control Plane VIP:** `192.168.74.50` (kube-vip, `ens33`)

---

## 3. RKE2 Node Token

```
5f1da65a9cfabf52f716eb262076870fcb9a46f7e59523c2
```

Kaynak: `/etc/rancher/rke2/config.yaml` (tüm node'larda).
vault.yml key: `vault_rke2_token`.

---

## 4. Namespace Yapısı

> Tüm ortamlarda namespace convention `smp-*` prefix'lidir.

| Namespace | Pod | İçerik | Durum |
|-----------|-----|--------|-------|
| `kube-system` | - | Cilium, Hubble, CoreDNS, kube-vip, ingress-nginx, metrics-server | ✅ |
| `cilium-secrets` | - | Cilium mTLS / Hubble cert | ✅ |
| `cattle-system` | - | Rancher + cert-manager (Turtles/CAPI **disabled** — airgap uyumsuz, kullanılmıyor) | ✅ |
| `longhorn-system` | - | Longhorn distributed block storage | ✅ |
| `smp-secret` | 3 | HashiCorp Vault HA (Raft, 3 pod `vault-0/1/2`) | ✅ |
| `smp-observability` | 20 | ECK + Kibana + Jaeger + Prometheus + Grafana + APM + OTel + Heartbeat | ✅ |
| `smp-ingress` | 1 | HAProxy (PG Patroni + RMQ cluster internal LB) | ✅ |
| `smp-api` | 12 | SMP REST API servisleri | ✅ |
| `smp-worker` | 16 | SMP background worker'lar | ✅ |
| `smp-ui` | 2 | SMP Web UI (Platform UI + Router UI) | ✅ |
| `smp-delivery` | 9 | ArgoCD (GitOps, app-of-apps `smp-delivery` root) | ✅ |
| `smp-devsecops` | - | Sonar / Fortify scanners | ⏳ Scope dışı |
| `smp-sre` | 1 | SRE workstation pod (`sre-tools` image: ansible + kubectl + helm + hubble + grpcurl). Ansible komutları in-cluster bu pod'dan çalıştırılır. Kullanım: `kubectl -n smp-sre exec -it deploy/sre -- bash` | ✅ |
| `smp-mta` | - | Mail Transfer Agent | ⏳ Scope dışı |
| `smp-mockup` | - | Mockup services (SMSC vb.) | ⏳ Scope dışı |

> ⏳ olanlar Zurich PROD scope'una dahil değil. İstenirse `customers/legacy-prod/argocd/` app-of-apps'e eklenerek deploy edilir.

---

## 5. Domain & URL + Mini Topology

### Topology

```
                  Internet
                     |
             [ Customer Public DNS — §11 ]
          <customer-domain>  ->  10.12.9.50 (NAT)
                     |
                     v
       [ ZRH-Y-APGW @ 10.12.9.50 ]  <-- Nginx API Gateway (keepalived A/P, TLS)
                     |
                     v
       [ K8s Ingress Nginx via kube-vip 192.168.74.50 ]
                     |
                     v
       [ K8s Services / Pods (smp-api, smp-worker, smp-ui, ...) ]
                     |
                     v
    [ Data Layer VMs: PostgreSQL, MongoDB, Redis, RabbitMQ, etcd, SeaweedFS ]
```

### Domain Routing (customer-domain TBD)

> Müşteri DNS hazır olana kadar erişim VIP üzerinden (VPN gerekli). NodePort'lar temp.

| Kullanım | Domain | Backend |
|----------|--------|---------|
| UI | `smp-app.<customer-domain>` | APGW VIP → smp-ui-root-ingress → `smp-ui.smp-ui:8080` |
| API | `smp-api.<customer-domain>` | APGW VIP → smp-api ingress (includes `/identity/*` OIDC) |
| Router | `smp-r.<customer-domain>` | APGW VIP → smp-router-api (smp-router ns, click/open tracking) |
| CDN | `smp-cdn.<customer-domain>` | APGW VIP → SeaweedFS S3 `192.168.74.37:8333` |

> API Gateway HTTPS/443'ten public request alır, internal K8s Ingress'e proxy'ler. Doğrudan NodePort erişimi sadece admin/debug içindir.

---

## 6. Services

> K8s URL format: `service.namespace:port` (FQDN: append `.svc.cluster.local`).
> Tüm external URL'ler VIP `192.168.74.50` üzerinden (VPN gerekli).

### 6.1 Platform & API

| Component | Interim URL (`zrh-*.aka.sm`) | Customer URL (after DNS) | K8s URL | User | Password |
|-----------|-------------------------------|--------------------------|---------|------|----------|
| Platform UI | `https://zrh-app.aka.sm/ui/account/login` | `https://smp-app.<customer-domain>/ui/account/login` | `smp-ui.smp-ui:8080` | - | - |
| Router UI | `https://zrh-r.aka.sm/router` | `https://smp-r.<customer-domain>/router` | `smp-router-ui.smp-ui:8080` | - | - |
| Common Swagger | `https://zrh-api.aka.sm/common/swagger/index.html` | `https://smp-api.<customer-domain>/common/swagger/index.html` | `smp-common-api.smp-api:5036` | - | - |
| Identity (OIDC) | `https://zrh-api.aka.sm/identity/*` | `https://smp-api.<customer-domain>/identity/*` | `smp-identityserver-api.smp-api:5016` | - | - |
| CDN (S3) | `https://zrh-cdn.aka.sm/<bucket>/<key>` | `https://smp-cdn.<customer-domain>/<bucket>/<key>` | `seaweedfs-s3.smp-data:8333` | - | - |

> **Interim test domain (`zrh-*.aka.sm`)** SmartMessage-operated, GoDaddy `*.aka.sm` wildcard cert (browser native trust). Public DNS (Cloudflare) → APGW VIP `10.12.9.50`. Customer kendi domain + wildcard cert teslim edene kadar bu domain üzerinden test/UAT yapılır. Geçişte sadece APGW vhost server_name + cert dosyası swap; cluster ve veri katmanı dokunulmaz. (2026-05-06: previous self-signed `*.zurich.local` decommissioned.)

### 6.2 K8s Management

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Rancher | `https://192.168.74.50:31443` (HTTP `:31843` → HTTPS redirect) | `rancher.cattle-system:443` | `admin` | `uSHkS2QnUlAheEoP2qvUu9vY` (vault: `smp/admin_ui/rancher`; `kubectl -n cattle-system get secret rancher-admin-password -o jsonpath='{.data.password}' \| base64 -d`) |
| ArgoCD | `http://192.168.74.50:31180` (HTTPS `:31480`) | `argocd-server.smp-delivery:443` | `admin` | `QVBJrV-nkIdPmlgC` (initial-admin-secret; rotated post-bootstrap) |
| RKE2 API | `https://192.168.74.50:6443` | - | - | mTLS via kubeconfig |
| Longhorn UI | `http://192.168.74.50:32088` | `longhorn-frontend.longhorn-system:80` | - | noauth (internal) |

### 6.3 Observability (`smp-observability` namespace)

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Grafana | `http://192.168.74.50:32080` | `kube-prometheus-grafana.smp-observability:80` | `admin` | `ZrhProd2026!Grafana` (vault: `smp/admin_ui/grafana`) |
| Hubble UI | `http://192.168.74.50:31235` | `hubble-ui.kube-system:80` | - | noauth (Cilium flow visualization, eBPF-based L3/L4/L7 observability) |
| Prometheus | `http://192.168.74.50:31777` | `kube-prometheus-kube-prome-prometheus.smp-observability:9090` | - | noauth |
| Alertmanager | ClusterIP only | `kube-prometheus-kube-prome-alertmanager.smp-observability:9093` | - | noauth |
| Elasticsearch | `https://192.168.74.50:30909` | `elasticsearch-nodeport.smp-observability:9200` | `elastic` | `XWghHOr7yINctAdUNzEPlSxd` |
| Kibana | `http://192.168.74.50:30602` | `kibana-nodeport.smp-observability:5601` | `elastic` | `XWghHOr7yINctAdUNzEPlSxd` |
| Jaeger UI | `http://192.168.74.50:31388` | `jaeger-nodeport.smp-observability:16686` | - | noauth |
| APM Server (agent endpoint) | `http://192.168.74.50:31200` | `apm-server.smp-observability:8200` | - | noauth (data ingestion) |
| APM UI (Kibana) | `http://192.168.74.50:30602/app/apm` | same Kibana | `elastic` | `XWghHOr7yINctAdUNzEPlSxd` |
| Uptime (Kibana) | `http://192.168.74.50:30602/app/uptime` | same | `elastic` | same |
| Synthetics (Kibana) | `http://192.168.74.50:30602/app/synthetics` | same | `elastic` | same |
| Logs (Kibana) | `http://192.168.74.50:30602/app/observability-logs-explorer` | same | `elastic` | same |
| OTel Collector (gRPC) | `192.168.74.50:32417` | `otel-collector.smp-observability:4317` | - | - |
| OTel Collector (HTTP) | `192.168.74.50:32418` | `otel-collector.smp-observability:4318` | - | - |

### 6.4 Security (Vault) — `smp-secret` namespace

| Component | External URL | K8s URL | User | Auth |
|-----------|--------------|---------|------|------|
| Vault UI / API | `http://192.168.74.50:30820` | `vault.smp-secret:8200` | token | Root token (§7) |
| Vault (active node) | `http://192.168.74.50:30820` (via `vault-active` NodePort) | `vault-active.smp-secret:8200` | - | - |
| Vault (standby) | - | `vault-standby.smp-secret:8200` | - | - |

> NodePort 30820 `smp-helm/smp-secret` wrapper default'larında (smp-helm!43). 30821 cluster-internal TLS için rezerve.

### 6.5 Infrastructure (Ingress & Messaging)

HAProxy internal service `haproxy.smp-ingress.svc.cluster.local` (SMP api/worker pod'ları buraya bağlanır).

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| HAProxy Stats | `http://192.168.74.50:30989/stats` | `haproxy.smp-ingress:8989` | `admin` | `ZrhH4pr0xyStats!2026` (vault: `smp/admin_ui/haproxy_stats`) |
| HAProxy — PG Primary | `192.168.74.50:30502` | `haproxy.smp-ingress:5002` | `odc` | `zrh_odc_87439fd996ad60c8` |
| HAProxy — PG Replica | `192.168.74.50:30503` | `haproxy.smp-ingress:5003` | `odc` | `zrh_odc_87439fd996ad60c8` |
| HAProxy — RMQ NoSSL | `192.168.74.50:30672` | `haproxy.smp-ingress:5672` | `smartmessage` | `zrh_smp_f084b08aec61842c` |
| HAProxy — RMQ SSL | `192.168.74.50:30671` | `haproxy.smp-ingress:5671` | `smartmessage` | same |
| RabbitMQ Mgmt (NoSSL) | `http://192.168.74.50:31672` | `haproxy.smp-ingress:15672` | `smartmessage` | same (DEV/UAT parite NodePort) |
| RabbitMQ Mgmt (SSL) | `https://192.168.74.50:31671` | `haproxy.smp-ingress:15671` | `smartmessage` | same (DEV/UAT parite NodePort) |
| API Gateway | `10.12.9.50` (VIP) | VM (APGW-01/02 keepalived A/P) | - | - |

### 6.6 Harici VM Servisleri (Data Layer — direkt erişim)

> Uygulamaların normal yolu HAProxy (§6.5). Bu tablo DBA / debug için direkt erişimdir.

| Component | External URL / Port | Host (VM) | User | Password |
|-----------|---------------------|-----------|------|----------|
| PostgreSQL (admin) | `192.168.74.20-22:5432` | PSQL-01/02/03 | `postgres` | `xuW6H9HfEC7aLjSZSNr0DW5U` |
| PostgreSQL (replication) | `192.168.74.20-22:5432` | PSQL-01/02/03 | `replicator` | `FZ1LLZfQ4fTVvJ1CBfs7yyQl` |
| PostgreSQL (app) | `192.168.74.20-22:5432` | PSQL-01/02/03 | `odc` | `zrh_odc_87439fd996ad60c8` |
| MongoDB (admin) | `192.168.74.23:27017` | MONG-01 primary | `admin` | `20qmQLGlzzedIEWD5Rrm3LVN` |
| Redis (plain) | `192.168.74.26:6379` | RDIS-01 master | - | `Z5KIWiynIp0dXNYaDBjRGw62` |
| Redis (TLS) | `192.168.74.26:6380` | RDIS-01 master | - | same |
| Redis Sentinel (plain) | `192.168.74.26-28:26379` | RDIS-01/02/03 | - | same |
| Redis Sentinel (TLS) | `192.168.74.26-28:26380` | RDIS-01/02/03 | - | same |
| RabbitMQ (admin) | `192.168.74.29:5672/5671` | RBMQ-01 | `admin` | `rhzpiRpAgXfvX1sL7HwExhDE` |
| RabbitMQ (app) | `192.168.74.29-31:5672/5671` | RBMQ-01/02/03 | `smartmessage` | `zrh_smp_f084b08aec61842c` |
| RabbitMQ Mgmt (direkt) | `http://192.168.74.29:15672` | RBMQ-01 | `admin` | `rhzpiRpAgXfvX1sL7HwExhDE` |
| RabbitMQ Erlang cookie | - | RBMQ cluster shared | - | `NIUVCHTDRNDWDQTSIPMO` |

#### 6.6.1 RabbitMQ Enabled Plugins (3-node cluster, all nodes)

15 plugins enabled per node — kalıcı olarak `roles/rabbitmq/defaults/main.yml::rabbitmq_plugins` listesinde tanımlı. Eksik node'a `playbooks/rabbitmq.yml` re-run ile gelir.

| Plugin | Kategori | Amaç |
|--------|----------|------|
| `rabbitmq_management` | Mgmt | Web UI + REST API (15672/15671) |
| `rabbitmq_prometheus` | Mgmt | `/metrics` endpoint (15692) |
| `rabbitmq_top` | Mgmt | Erlang process top — UI tab |
| `rabbitmq_delayed_message_exchange` | Exchange | x-delayed-message tipi (community plugin, `.ez` ansible role tarafından deploy ediliyor — 69+ exchange aktif kullanımda) |
| `rabbitmq_shovel` | Routing | Cluster-arası queue aktarım |
| `rabbitmq_shovel_management` | Routing | Shovel UI tab |
| `rabbitmq_consistent_hash_exchange` | Exchange | Consumer load-balance hash routing |
| `rabbitmq_random_exchange` | Exchange | Random binding routing |
| `rabbitmq_recent_history_exchange` | Exchange | Bind sonrası son N mesaj replay |
| `rabbitmq_event_exchange` | Observability | Internal events → `amq.rabbitmq.event` exchange |
| `rabbitmq_sharding` | Streams | Auto-shard policy |
| `rabbitmq_stream` | Streams | Stream protocol (5552) |
| `rabbitmq_stream_management` | Streams | Stream UI tab |
| `rabbitmq_auth_mechanism_ssl` | Auth | mTLS client cert SAN auth |
| `rabbitmq_tracing` | Debug | Firehose tracing — UI tab |

> Implicit (auto-enabled, listede yok ama yüklü): `management_agent`, `web_dispatch`, `peer_discovery_common`, `rabbitmq_peer_discovery_k8s` (k8s discovery — VM-mode'da pasif).
>
> **Doğrulama:** `ssh thor@192.168.74.29 sudo rabbitmq-plugins list -E -m` (her node'da 15 satır dönmeli).
| etcd (Patroni DCS) | `192.168.74.32-34:2379` | ETCD-01/02/03 | - | (plain, internal) |
| SeaweedFS Master | `http://192.168.74.37:9333` | SWFS-01 | - | noauth |
| SeaweedFS Volume | `http://192.168.74.37:8080` | SWFS-01 | - | noauth |
| SeaweedFS Filer | `http://192.168.74.37:8888` | SWFS-01 | - | noauth |
| SeaweedFS S3 (admin) | `http://192.168.74.37:8333` | SWFS-01 | `swfs_admin` | `tjyQ2Z48jDWgKVfzYNj3mJPmjpDRod` |
| SeaweedFS S3 (app) | `http://192.168.74.37:8333` | SWFS-01 | `swfs_app` | `FmmY15vdU8iJAwGlZizqkfpYlSEvCp` |

---

## 7. Vault (`smp-secret` namespace)

| Key | Value |
|-----|-------|
| Address (external) | `http://192.168.74.50:30820` |
| Address (K8s internal) | `http://vault.smp-secret.svc.cluster.local:8200` |
| Seal Type | Shamir (5 shares, threshold 3) |
| HA | 3 pod Raft cluster (`vault-0/1/2`) — `vault-0` active |
| Root Token | `hvs.pwbnVphXxUUeg3olTAQoIZtR` (vault.yml::vault_root_token, no expiry; mirror at `smp/system/root_token`; **re-init #4 2026-05-11 — recovery from lost shamir keys**) |
| App Scoped Token (smp-app policy, 720h periodic) | `hvs.CAESIJR21ojLpSPF8CeIUeEDRYsiOsOreMVl5u7qBGqLQJWNGh4KHGh2cy5Nc1ZPa1F6eGxGQmFJSGwwZFNoV1ZyZ1Y` (path: `smp/system/app_token`; K8s Secret: `vault-token-secret/data.token` per app namespace; chart-managed via `customers/legacy-prod/values/{smp-ui,_data-layer}.yaml::global.vaultTokenBase64`; policy = KV-RO `smp/data/*` + `smp/metadata/*` + `pki_int/issue/kestrel-app` update) |
| Eski tokens (geçersiz — recovery sonrası rotate) | ~~`hvs.9xW0uGuI688mLS24IU1XIT9P`~~ (eski root), ~~`hvs.CAESIBZl8qLfUGTbYi1XDr9fC9zsAuJxnAlm794MzyXbDD55Gh4KHGh2cy5XTHdpa2sxaUZzSGpNTmFRbkJ2eXBFUHk`~~ (eski app token) |
| Version | hashicorp/vault 1.21.4 |
| Storage | Raft (Longhorn PVC: dataStorage 10Gi, auditStorage 5Gi) |
| KV Engine | `smp/` (v2), path: `smp/prod/Prod_<Service>_<Role>` |

### Unseal Keys (3 of 5 gerekli — **re-init #4 2026-05-11**)

| # | Key |
|---|-----|
| 1 | `o/1vno5hrmzLElm90dgiWfgkCnvSeDDJCvoGWtHFJEXR` |
| 2 | `DysU41ey5I4H9edyH0Pyzu9lek/HTmp+L4NCbi22kx1p` |
| 3 | `2Vff8EbPwkODrVuC+nGG4T0ySuclE4pI8lTw8p4hngtH` |
| 4 | `UzvjrpFVYuLiedNJ6rone6yEGKGipz3E9ohy2fxGj35h` |
| 5 | `ruzhVHH6/13YphV1Ss1Q3y4V5wYIgnTAhM7VaMEjZHFT` |

### PKI (Intermediate CA — apps pull client cert at startup)

```
Engines:
  - pki/          Root CA          CN=SmartMessage Root CA
  - pki_int/      Intermediate CA  CN=SmartMessage Intermediate CA
Roles: data-server-only, data-cluster-svr-cli, data-client-only, ingress-tls, kestrel-app
```

### AppRole (pki-issue policy)

```
role_id:    2a441bdf-4d3e-374b-68d8-02576034d4ea
secret_id:  5ad0c07a-fabd-b1f3-7061-f30d3c05c4b0
policy:     pki-issue (capabilities=update on pki_int/issue/*)
```

> **Re-init #4 (2026-05-11):** Shamir keys lost — md/vault.yml/KV'deki 5 keys live shamir state ile uyuşmuyordu (10/10 combo generate-root MAC fail). Full destructive recovery: KV export (64 entries) + raft snapshot (37MB) backup → PVC delete + STS scale 0→1 fresh init → new root token + 5 new unseal keys → KV re-seed → PKI Root + Intermediate CA + 7 role (data-server-only, data-cluster-svr-cli, data-client-only, ingress-tls, kestrel-app, smtp-app, identity-signing) + AppRole + ansible-pki role + pki-issue policy + K8s auth + smp-app policy + VSO kubernetes role bootstrap. **Eski PKI private keys kaybedildi → data-layer cert rotation gerekli** (smp-ansible vault-agent role re-run, 13 host).

### Vault Hierarchical Layout (Stage 1.1+2.1+3.1+3.2, seeded 2026-05-01)

ZRH Vault'a DEV pattern'ı tamamen yansıtıldı:

```
smp/data/
├── admin_ui/       9 entry   (rancher, argocd, grafana, haproxy_stats
│                              + 5 placeholder: hubble_ui, prometheus, jaeger, longhorn, seaweed_ui)
├── data_layer/    14 entry   (smp/prod/Prod_* legacy'den migrate edildi - framework MR !182 hazırlığı)
├── certificates/   1 entry   (apgw_tls historical, retired 2026-05-06 in favour of GoDaddy *.aka.sm wildcard at certs/aka.sm/wildcard.{crt,key} loaded by APGW directly via nginx_tls_cert_src)
├── infrastructure/ 4 entry + vm_root/* (25 entry)
└── system/         4 entry   (root_token, app_token, ansible_pki_approle, vault_unseal_keys)
```

`smp/prod/Prod_<X>` legacy path'leri framework MR !182 (data_layer/ prefix) deploy oluncaya kadar **alias** olarak kalıyor. Yeni app build/redeploy sonrası `smp/data/data_layer/<x>` okunur — eski path 30g sonra silinir.

### Vault Secrets (KV v2 — `smp/prod/`)

> Canlı cluster kaynağı (SMP uygulamaları bu KV'den okur). Okuma:
> ```
> kubectl -n smp-secret exec vault-0 -- \
>   vault kv get -field=password smp/prod/<key>
> ```

| Path | Key | Password | Açıklama |
|------|-----|----------|----------|
| `Prod_Sql_Default` | password | `zrh_odc_87439fd996ad60c8` | PostgreSQL DEFAULT (app user `odc` via HAProxy primary) |
| `Prod_Sql_Replica` | password | `zrh_odc_87439fd996ad60c8` | PostgreSQL REPLICA (app user `odc` via HAProxy replica) |
| `Prod_Sql_Common_Default` | password | `zrh_odc_87439fd996ad60c8` | PostgreSQL COMMON_DEFAULT |
| `Prod_Sql_Common_Replica` | password | `zrh_odc_87439fd996ad60c8` | PostgreSQL COMMON_REPLICA |
| `Prod_Mongo_Default` | password | `20qmQLGlzzedIEWD5Rrm3LVN` | MongoDB DEFAULT |
| `Prod_Mongo_Audience` | password | `20qmQLGlzzedIEWD5Rrm3LVN` | MongoDB AUDIENCE |
| `Prod_Mongo_History` | password | `20qmQLGlzzedIEWD5Rrm3LVN` | MongoDB HISTORY |
| `Prod_Mongo_Permission` | password | `20qmQLGlzzedIEWD5Rrm3LVN` | MongoDB PERMISSION |
| `Prod_Redis_Default` | password | `Z5KIWiynIp0dXNYaDBjRGw62` | Redis DEFAULT |
| `Prod_Rabbit_Default` | password | `zrh_smp_f084b08aec61842c` | RabbitMQ DEFAULT (app user `smartmessage`) |
| `Prod_Elastic` | password | `XWghHOr7yINctAdUNzEPlSxd` | Elasticsearch (elastic user) |
| `Prod_S3_Default` | password | `tjyQ2Z48jDWgKVfzYNj3mJPmjpDRod` | SeaweedFS S3 admin |

> **Admin-level (VM-direkt) erişim için KV'de kayıt yok** — PostgreSQL `postgres` superuser, MongoDB `admin`, RabbitMQ `admin`, SeaweedFS `swfs_admin` sadece `vault.yml` (ansible-vault) altında tutulur; uygulamalar bunları kullanmaz, sadece DBA/debug için.

### Unseal (pod restart sonrası)

```bash
for p in vault-0 vault-1 vault-2; do
  for k in \
    fKOx/JAu5u4z94nMW7ky6yxJ/Ot2NkouVL3eH7nfUoPg \
    iPKD0WXZP3lSuPerih0h/JY5NT9X6BM4GxlfKyNUfdQX \
    6TJY4J+y5H+yHenR9/UfeaF63TPLYJPACzGMZ2WjVfp9; do
      kubectl -n smp-secret exec $p -- sh -c "VAULT_ADDR=http://127.0.0.1:8200 vault operator unseal $k"
  done
done
```

Veya Ansible tek seferde:
```bash
ansible-playbook -i customers/legacy-prod/k8s.yml playbooks/vault-bootstrap.yml \
  --vault-password-file=~/.config/ansible/legacy-prod-vault-pass
```

---

## 8. Component Versions (LIVE K8s — 2026-04-22)

| Component | Version | Namespace | NodePort |
|-----------|---------|-----------|----------|
| RKE2 (K8s) | v1.35.3+rke2r3 | - | API: 6443 |
| containerd | 2.2.2-k3s1 (bundled) | - | - |
| Cilium + Hubble (CNI) | 1.19.1 | kube-system | - |
| CoreDNS | 1.13.1 | kube-system | - |
| Ingress Nginx | 1.14.5 (chart 4.14.503) | kube-system | HTTP: 30080, HTTPS: 30443 |
| Metrics Server | 0.8.0 | kube-system | - |
| kube-vip | (RKE2 static pod) | kube-system | VIP :6443 |
| Rancher | v2.14.0 | cattle-system | HTTPS: 31443, HTTP: 31843 |
| cert-manager | v1.20.2 | cattle-system | - |
| Longhorn | v1.11.1 | longhorn-system | UI: 32088 |
| HashiCorp Vault | 1.21.4 (chart via smp-helm/smp-secret) | smp-secret | 30820 |
| ECK Operator | 3.3.2 | smp-observability | - |
| Elasticsearch | **8.19.14** | smp-observability | 30909 |
| Kibana | 8.19.14 | smp-observability | 30602 |
| APM Server | 8.18.0 | smp-observability | 31200 |
| Heartbeat | 8.18.0 | smp-observability | - |
| Prometheus | (kube-prometheus-stack 83.6.0) | smp-observability | 31777 |
| Grafana | (chart latest) | smp-observability | 32080 |
| Jaeger | v2.17.0 (chart 4.7.0) | smp-observability | UI: 31388 |
| OTel Collector (contrib) | 0.147.0 | smp-observability | gRPC: 32417, HTTP: 32418 |
| HAProxy | 3.3.5 | smp-ingress | 30989 |
| ArgoCD | v3.3.5 (argo/argo-cd chart 9.4.16) | smp-delivery | HTTP: 31180, HTTPS: 31480 |
| sre-tools | `smp-helm/smp-sre` 1.0.0 | smp-sre | — (exec-only) |
| SMP API / Worker / UI | chart `smp-helm/smp-{api,worker,ui}-chart` 1.0.1 (appVersion 2.13.0) | smp-api / smp-worker / smp-ui | 32200, 32201 (temp UI) |

---

## 9. Observability Topology

```
App --OTLP--> OTel Collector --> APM Server --> Elasticsearch (APM indices)
                              --> Jaeger (in-memory traces)
                              --> Prometheus (spanmetrics)
                              --> Elasticsearch (OTel native indices)
App --Serilog--> Elasticsearch (log indices)
Heartbeat --> Elasticsearch (uptime/synthetics indices)
```

---

## 10. kubectl Access

### From Master Node

```bash
ssh -i ~/.ssh/zurich_thor thor@192.168.74.40
sudo kubectl --kubeconfig=/etc/rancher/rke2/rke2.yaml get nodes
```

### From Local Machine

```bash
ssh -i ~/.ssh/zurich_thor thor@192.168.74.40 "sudo cat /etc/rancher/rke2/rke2.yaml" \
  | sed 's|https://127.0.0.1:6443|https://192.168.74.50:6443|' > ~/.kube/zurich
chmod 600 ~/.kube/zurich
export KUBECONFIG=~/.kube/zurich
kubectl get nodes
```

> VPN üzerinden `192.168.74.50:6443` ulaşılabilir olmalı.

### Helm

```bash
ssh -i ~/.ssh/zurich_thor thor@192.168.74.40
helm list -A
```

Repo'lar: `elastic`, `rancher-stable`, `hashicorp`, `prometheus-community`, `jaegertracing`, `open-telemetry`, `jetstack`, `longhorn`, `cilium`, `argo`.

### ArgoCD CLI

```bash
argocd login 192.168.74.50:31180 --username admin --password QVBJrV-nkIdPmlgC --insecure
argocd app list
argocd app sync smp-delivery
```

---

## 11. Customer Action Items (DNS + TLS)

Public DNS ve wildcard TLS müşteri tarafından sağlanacak. Hazır olana kadar erişim VIP IP üzerinden.

### 11.1 Public DNS Kayıtları

Placeholder: `<customer-domain>` (örn. `smp.zurich.ch`).

| Kayıt | Hostname | Hedef | Kullanım |
|-------|----------|-------|----------|
| A / CNAME | `smp-api.<customer-domain>` | APGW VIP (NAT → `10.12.9.50`) | SMP REST API (includes `/identity/*`) |
| A / CNAME | `smp-app.<customer-domain>` | APGW VIP | SMP Web UI |
| A / CNAME | `smp-cdn.<customer-domain>` | APGW VIP | CDN / SeaweedFS S3 |
| A / CNAME | `smp-r.<customer-domain>` | APGW VIP | Campaign click/open tracking |

Wildcard alternatifi: `*.<customer-domain>` → APGW VIP.

### 11.2 Wildcard TLS Cert

Müşteriden beklenen: `*.<customer-domain>` için PEM dosyaları:
- `wildcard.<customer-domain>.crt`
- `wildcard.<customer-domain>.key`
- `wildcard.<customer-domain>.ca.crt`

Nginx APGW `group_vars/nginx.yml` üzerinden configure:
```yaml
nginx_tls_cert_src: "{{ playbook_dir }}/../certs/<customer-domain>/wildcard.crt"
nginx_tls_key_src:  "{{ playbook_dir }}/../certs/<customer-domain>/wildcard.key"
```

---

## 12. Change Log

| Tarih | Versiyon | Değişiklik |
|-------|----------|------------|
| 2026-04-17 | v1.0 | İlk sürüm. RKE2 cluster up (5/5 Ready), Vault HA init (Root+Intermediate CA, AppRole), data layer cert rotate, smp-observability 19/19 Running, Rancher deploy |
| 2026-04-18 | v1.1 | HAProxy (smp-ingress) — Patroni + RMQ cluster routing. PG `odc` + 7 `smp_zurich_prod_*` DBs; RMQ `smartmessage` + `smp_zurich_prod` vhost. smp-api (12 pod), smp-worker (16 pod), smp-ui (2/2 Ready) deploy |
| 2026-04-19 | v1.2 | KUBM-03 (192.168.74.41) eklendi, 3-node control-plane Ready |
| 2026-04-20 | v1.3 | K8s storage: Longhorn (smp-helm/longhorn-system, 3-replica, default SC). Tüm PVC (SMP + observability + Vault) Longhorn'a migrate. Vault re-init #2 (yeni Root+Intermediate CA + AppRole). Rancher HTTPS NodePort 31443 + admin password pinning job |
| 2026-04-21 | v1.4 | Patroni replication incident — psql-01/03 replica walreceiver düştü. Fix: `patronictl reinit smp-pg-prod zrh-y-psql-01/03 --force` → 3 node streaming |
| 2026-04-22 | v2.0 | Patroni WAL retention kalıcı fix ([smp-ansible!31](https://gitlab.com/smartmessage/devops-team/smp-ansible/-/merge_requests/31) — wal_keep_size 1GB→8GB, max_slot_wal_keep_size 32GB). Vault chart wrap ([smp-helm!43](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/43) — NodePort 30820/30821 baked-in). smp-helm customers/legacy-prod/ consolidation ([smp-helm!44](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/44)) + ArgoCD adoption ([smp-helm!48](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/48)). ArgoCD deploy (`smp-delivery` ns, argo/argo-cd 7.6.12, NodePort 31180/31480). Repo rename `sm.ansible` → `smp-ansible`. Docs v2.0 (DEV pattern'a hizalı) |
| 2026-04-22 | v2.1 | ArgoCD upgrade 7.6.12 → 9.4.16 (argocd v3.3.5, DEV ile aynı). Chart deps tamamı vendored (longhorn + vault + rancher + cert-manager tarball'ları git'te). smp-sre Zurich'e deploy edildi ([smp-helm!51](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/51)) — ansible komutları `smp-sre` ns'indeki `sre-tools` pod'undan çalıştırılır |
| 2026-04-22 | v2.2 | Repo reorg: chart folder'ları namespace ile hizalandı (haproxy-chart→smp-ingress, sre-chart→smp-sre, vault-chart→smp-secret, observability-chart→smp-observability vb., [smp-helm!61-62](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/62)). Root `argocd/` → `smp-delivery/` ([smp-helm!66](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/66)). smp-ml (spark), nginx-dmz, docker/ silindi. imagePullSecret standardize → `gitlab-imagepull` ([smp-helm!67](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/67) + [smp-ansible!47](https://gitlab.com/smartmessage/devops-team/smp-ansible/-/merge_requests/47)) |
| 2026-04-22 | v2.3 | Longhorn recovery: `nodes.longhorn.io` + 6 diğer CRD eksikti → helm template apply ile restore. Longhorn helm re-install (hooks skip). Vault re-init #3 — vault-1/2 Longhorn PVC corruption + vault-0 stale leader IP nedeniyle raft cluster dağılmıştı; 3 PVC silindi, fresh init + raft join + unseal. Yeni root token + unseal keys (yukarıdaki §7 güncel). PKI Root/Intermediate CA + AppRole henüz recreate edilmedi |
| 2026-04-22 | v2.4 | Vault PKI Root/Intermediate CA + 5 role + AppRole yeniden kuruldu (`playbooks/vault-bootstrap.yml --tags pki,approle`). Yeni role_id §7'de. Rancher Turtles (embedded CAPI) kapatıldı — airgap'ta kuberlr upstream kubectl download yapamıyor, CAPI kullanılmıyor ([smp-helm!77](https://gitlab.com/smartmessage/devops-team/smp-helm/-/merge_requests/77) — `rancher.features=embedded-cluster-api=false`). `cattle-turtles-system` + `cattle-capi-system` namespace'leri silindi |
| 2026-04-25 | v2.5 | ES + Kibana fresh PVC re-init (8.18→9.3 upgrade path desteklenmediği için CR + PVC silinip 8.19.14'e fresh kuruldu). ECK yeni `elasticsearch-es-elastic-user` parolası ürettiği için Vault `smp/prod/Prod_Elastic` ve §6 + §8 doc tablolarındaki `elastic` kullanıcı parolası `XWghHOr7yINctAdUNzEPlSxd` olarak güncellendi. ES heap 1Gi→4Gi (`spec.nodeSets[0].podTemplate.spec.containers[0].resources.limits.memory=4Gi`, `ES_JAVA_OPTS=-Xms2g -Xmx2g`). OTel collector pod 1Gi→4Gi memory + memory_limiter 512→3072 Mi + ES/Jaeger exporter timeout 30s + retry + queue 20k. Slack webhook tüm 11 servis için tek-kanal `B0AUSQ591GF` (Zurich pattern, `customers/legacy-prod/values/_data-layer.yaml`). smp-helm `customers/legacy-prod/values/smp-observability.yaml` ile ES+Kibana 8.19.14 pinlendi (DEV main 9.3.3 verified ama Zurich single-node yetersiz, ECK 3.4 stable bekleniyor) |
| 2026-04-27 | v2.8 | **Hubble enable + RabbitMQ full plugin set + bookmark/port doc fix.** (1) **Hubble was disabled on ZRH** (DEV/UAT/PROD'da hep açıktı, ZRH unique anomaly) → 13 saat hubble-relay CrashLoopBackOff (`hubble.enabled=false` → agent port 4244'te dinlemiyor → relay peer'lara connect edemiyor). Yeni `roles/kubernetes/templates/rke2-cilium-helmchartconfig.yaml.j2` + `tasks/server-first.yml` pre-deploy ([smp-ansible@…]) — Hubble agent + relay + UI NodePort 31235, ServiceMonitor `release: kube-prometheus`. **Live fix:** HelmChartConfig + cilium-config CM patch + cilium DS rollout + helm upgrade rke2-cilium 1.18.10→1.19.1 (chart bundled, RKE2 v1.35.3 default). 7 cilium resource'unun release ownership annotation'ı `cilium`→`rke2-cilium` patch'lendi (helm-install Job AlreadyExists conflict resolved). (2) **RabbitMQ 6 → 15 plugin** — `rabbitmq_top, rabbitmq_shovel_management, rabbitmq_consistent_hash_exchange, rabbitmq_random_exchange, rabbitmq_recent_history_exchange, rabbitmq_event_exchange, rabbitmq_stream_management, rabbitmq_auth_mechanism_ssl, rabbitmq_tracing` 9 plugin eksikti (community plugin `rabbitmq_delayed_message_exchange` `.ez` ile zaten kurulmuştu, ama mgmt UI'a sokmak için `rabbitmq_management` + diğer companion plugin'ler eksikti). Live: 3 node'da `rabbitmq-plugins enable …` (airgap upstream URL'leri çekemediği için `playbooks/rabbitmq.yml` common role'da fail veriyordu — `/tmp/zrh-rabbitmq-only.yml` skip-common bypass denendi ama certificates role'da bağlı bir bağımlılık nedeniyle düşüyor; manuel enable seçildi). Kalıcı liste: `roles/rabbitmq/defaults/main.yml::rabbitmq_plugins` (15 plugin) — fresh kurulumda otomatik gelir. (3) **`open-bookmarks.ps1` 2 düzeltme:** Hubble UI (31235) + Vault (30820) eklendi (eksiktiler), RabbitMQ Mgmt port `32293` → `32466` (live haproxy NodePort'a hizalandı). Source: `roles/customer-docs/templates/open-bookmarks.ps1.j2`. (4) **§6.5 NodePort tablosu** 4 stale port düzeltildi: RMQ NoSSL `31337→31160`, RMQ SSL `30092→32347`, Mgmt NoSSL `32293→32466`, Mgmt SSL `32056→31535` (haproxy svc'den live okundu). (5) Yeni §6.6.1 — RabbitMQ enabled-plugins tablosu (15 satır + kategoriler). (6) **vault-raft-snapshot 17 saatlik failure** — Rancher'da CronJob "Job has reached the specified backoff limit" görünüyordu. Root cause: `VAULT_ADDR=http://vault.smp-secret.svc.cluster.local:8200` (regular svc) 3 vault pod'unu round-robin'liyor, snapshot request standby pod'una düştüğünde `Error taking the snapshot: incomplete snapshot, unable to read SHA256SUMS.sealed file` (raft snapshot sadece active leader'dan alınabilir). Fix: chart template `vault/templates/raft-snapshot-cronjob.yaml` → `vault-active.<ns>.svc.cluster.local:8200` (active=true selector'lı svc, sadece leader'a hit eder). Live patch + manuel trigger ile doğrulandı (3.1 MB snapshot OK). Stale Failed Job objeleri (vault-audit-logrotate-29619510, -29620950, vault-raft-snapshot-29620980 + bir avuç verify/test run) temizlendi |
| 2026-04-27 | v2.7 | **Data-layer cert architecture overhaul + UI/login restore.** Cascade outage chronology: (1) vault-agent role rendered `<svc>.crt` and `<svc>.key` as TWO separate consul-template blocks → each block independently called `pki_int/issue/<role>` → cert+key her renewal'da farklı keypair → modulus mismatch, mongod açılamadı (`mongo.pem` cert+key bundle bekliyordu, hiç üretilmiyordu). **Bundle refactor:** yeni `templates/bundle.tpl.j2` tek PKI issue → JSON bundle; yeni `templates/vault-cert-reload.sh.j2` Ansible-rendered per-cert script (atomic split + modulus verify + sudo'lu reload, mismatch'te eski sağlam pair korunur); `agent.hcl` 4 template block → 1; sudoers daraltıldı. Mongo'ya özel: `pem_bundle: true` → `mongo.pem` otomatik. Mongo cert role: `data-server-only` → `data-cluster-svr-cli` (replica members mutually authenticate as server+client → "unsuitable certificate purpose" fix). Reload script `chmod 0640` → **`0600`** ([smp-ansible@0a43218]) — PG `0640+postgres:postgres` ownership ile reddediyordu, psql-03 reinit "start failed" verdi. Hepsi `playbooks/vault-agent.yml` ile 6 data node'a deploy edildi ([smp-ansible@36e8fed, 8e2b43c]). **(2) Mongo conn string** 1-IP+directConnection → 3-IP seed + `replicaSet=smp-rs-prod` + `readPreference=secondaryPreferred` ([smp-helm@afa2225, mehmet'in 8a69d0a trailing-comma fix']i]); rs.initiate() done, primary 192.168.74.23. **(3) Cilium CNI conflist'te portmap eksik** → Canal→Cilium migration sonrası ingress-nginx hostPort 80/443 silently bind etmiyordu, browser hiçbir IP'den UI'a erişemiyordu. Fix: `HelmChartConfig rke2-ingress-nginx` ile `controller.hostNetwork=true + dnsPolicy=ClusterFirstWithHostNet` ([smp-ansible@8b90995]). **(4) UI login chain:** smp-ui `reactAppApiBaseUrl` `http://`→`https://` (mixed-content fix, [smp-helm@0e82d40]); IS Authority cluster-internal URL → discovery doc'ta browser'a internal URL'ler dönüyordu. Yeni `globalApiConfig.identityConfig.publicAuthority` chart field'ı IS-only env override ([smp-helm@2b26926]) → ZRH `https://api.zurich.local/identity`. IS pod self-talk için CoreDNS `hosts` plugin HelmChartConfig ([smp-ansible@8e2b43c]): api/app/r/cdn.zurich.local → 192.168.74.50. **(5) Vault wildcard cert + IS-only CA trust (A.2 + minimal A.4):** `pki_int/issue/ingress-tls` ile `*.zurich.local` cert (90gün TTL) → K8s Secret `kube-system/ingress-tls-wildcard` → `controller.extraArgs.default-ssl-certificate` (artık "Acme Co Fake Certificate" yok, browser stable Vault-issued cert görüyor). IS pod'una `caBundleConfigMap` chart field + initContainer (system bundle + Vault chain merge) + `SSL_CERT_FILE=/shared/ca-bundle.crt` env → IS HttpClient self-talk Vault wildcard'ı trust ediyor ([smp-helm@1c38a01]). `smp-ca-bundle` ConfigMap (Vault `pki_int/cert/ca_chain` content) — şu an manuel `kubectl create cm`, Ansible automation TODO. **(6) common-api 401 "issuer is invalid":** IS publicAuthority ile JWT iss=`https://api.zurich.local`, ama common/audience/etc. kendi Authority env'iyle (cluster-internal) ValidIssuer set ediyordu → asymmetry. **Fix (live):** smp-global-config CM authority external + 11 smp-api deployment + 14 smp-worker + 2 smp-router'a `kubectl set env` + init+vol+SSL_CERT_FILE patch. Browser login OK doğrulandı. **Chart-wide A.4 commit (a640568) brokent → revert (d09d808):** sidecar container'lı chart'larda (smp-contentbuilder-api spamassassin) bulk YAML insert YAML'ı kırdı. ArgoCD smp-api/worker/router `automated.sync` **devre dışı** (live patches korunsun diye); chart-wide A.4 doğru helper template ile follow-up session işi. **(7) KEDA cluster'a hiç kurulmamıştı** → smp-api 11 ScaledObject sync fail. ZRH KEDA ArgoCD app eklendi ([smp-helm@8d75a13]). **(8) Customer-cert pattern doc:** `smp-helm/docs/CUSTOMER-CERT-ROLLOUT.md` ([smp-helm@122363b]) — A.1 (publicAuthority IS-only DONE), A.2 (Vault wildcard PARTIAL DONE), A.3 (CoreDNS hosts DONE), A.4 (chart-wide CA trust IS-only DONE, full pending), A.5 (full DEV-parity authority pending). Customer cert geldiğinde tek değişiklik: `ingress-tls-wildcard` Secret swap. **Diğerleri:** nginx-exporter scrape URI port 80→8081 ([smp-ansible@81a7a67]); vault-agent reload.tpl serial_number band-aid ([smp-ansible@b9b7af7], bundle.tpl içinde redundant). Browser login: ✅ doğrulandı. Patroni: psql-01 Leader / psql-02+03 streaming lag=0. Mongo replicaset: smp-rs-prod 3-node healthy. ArgoCD: 12 app Synced+Healthy, 3 app (smp-api/worker/router) automated sync devre dışı durumda |
| 2026-04-25 | v2.6 | **Rancher v2.14 airgap install.** 14/14 ArgoCD app Synced/Healthy. `rancher.systemDefaultRegistry=registry.gitlab.com/smartmessage/platform-artifacts` + `useBundledSystemChart=true` ile tüm system image'lar private registry'ye yönlendirildi. platform-artifacts: yeni `airgap-kubectl` Dockerfile (alpine + bash + coreutils + bundled kubectl v1.35.3, push as `rancher/kuberlr-kubectl:v5.0.0` alias) — turtles `cluster-api-operator-resources-cleanup` + `clusterctl-cm-cleanup` hook'ları artık runtime'da kubectl indirmeye çalışmıyor. `rancher/{shell,fleet,fleet-agent,system-upgrade-controller,rancher-webhook,turtles}` mirror'landı. smp-helm/rancher chart patch'leri: (a) `rancher-2.14.0.tgz` pre-upgrade + post-delete hook Job template'leri `.Values.imagePullSecrets` honor ediyor (upstream sadece ana Deployment'a uyguluyordu, hook SA'larına 403 alıyordu), (b) yeni `rancher-admin-bootstrap` SA + Role (secrets get/create) — admin-password-bootstrap Job v2.14 ile birlikte `rancher-nodeport-patch` SA'sındaki Service-only RBAC'tan dolayı `secrets is forbidden` hatası alıyordu. Zurich rancher app values: `imagePullSecrets: [{name: gitlab-imagepull}]`. smp-delivery parent app: `ignoreDifferences: /metadata/finalizers` (longhorn + rancher pre-delete hook'larından eklenen `pre-delete-finalizer.argocd.argoproj.io` git'te yok → child Application'lar kalıcı OOS görünüyordu). Rancher admin password rotated: `uSHkS2QnUlAheEoP2qvUu9vY`. Rancher v2.13.3→v2.14.0, cert-manager v1.14.4→v1.20.2 |
| 2026-05-06 | v2.9 | Doc refresh vs live cluster — passwords (Elastic + ArgoCD post-rotation), versions (Vault 1.21.2→1.21.4, Longhorn 1.9.1→**v1.11.1**, ECK 3.1.0→**3.3.2**, ES 8.15.3→**8.19.14**, Cilium 1.19.3→1.19.1 actual). VSO chart bootstrap key fix (smp-helm !292): `namespaces:` → `vaultBootstrapNamespaces:` parity. ZRH Vault `smp/admin_ui/rancher` live K8s Secret degeri ile yeniden seed edildi (drift fix; argocd/grafana/haproxy_stats zaten live ile esliydi). |
