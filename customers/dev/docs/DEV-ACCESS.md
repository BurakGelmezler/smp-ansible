# DEV Environment — Access Reference

**Version:** 1.0 | **Tarih:** 2026-04-16 | **Ortam:** DEV | **DC:** Doruk Net | **ESXi:** 10.111.109.83

> **Ortak bilgiler** icin `SHARED-DORUK-DC.md` dosyasina bakiniz (ESXi hostlari, vCenter, network/VLAN, VM standards, ISO konumu).

---

## 1. Cluster Info

| Key | Value |
|-----|-------|
| Environment | DEV |
| K8s Version | v1.35.3+rke2r3 |
| Container Runtime | containerd 2.2.2-k3s1 |
| CNI | Cilium v1.19.1 + Hubble (eBPF, KubeProxy enabled — RKE2 default) |
| OS | Rocky Linux 9.7 (Blue Onyx) |
| Kernel | 5.14.0-611.49.1.el9_7.x86_64 |
| RKE2 data-dir | `/mnt/data/rancher/rke2` (root partition korunur — master 100GB sdb / workers 400GB sda) |
| Longhorn | v1.11.1 (smp-helm chart) |
| Pod CIDR | 10.42.0.0/16 |
| Service CIDR | 10.43.0.0/16 |
| API Server | `https://10.111.46.60:6443` |
| ESXi Host | 10.111.109.83 |
| VLAN | 424 (10.111.46.0/24) |
| Kubeconfig | `~/.kube/config` (default) |

---

## 2. Nodes

> VM root/thor sifreleri ve OS hostname detaylari icin `DEV-VM-INVENTORY-v1.0.md` dosyasina bakiniz.

| VM | IP | Role | vCPU | RAM |
|----|-----|------|------|-----|
| DEV-X-KUBM-01 | 10.111.46.60 | control-plane,etcd | 4 | 16 GB |
| DEV-X-KUBW-01 | 10.111.46.61 | worker | 32 | 64 GB |
| DEV-X-KUBW-02 | 10.111.46.62 | worker | 32 | 64 GB |
| DEV-X-KUBW-03 | 10.111.46.63 | worker | 32 | 64 GB |

---

## 3. RKE2 Node Token
```
K10e16cec777d193949c06d1b588dbaf2496aac71a1af1dbc69f85f33fa3aa1f9bf::server:a8d2f1932c51847df55038b99b61db19
```
Kaynak: `/var/lib/rancher/rke2/server/node-token` (master uzerinde)

---

## 4. Namespace Yapisi

> Tum ortamlarda namespace convention `smp-*` prefix'lidir.

| Namespace | Pod | Icerik |
|-----------|-----|--------|
| `kube-system` | - | Cilium, Hubble, CoreDNS, Ingress Nginx, Metrics Server |
| `smp-api` | 12 | API servisleri |
| `smp-worker` | 16 | Worker/Consumer'lar |
| `smp-ui` | 2 | Router UI, Platform UI |
| `smp-demo` | 1 | WebSDK Demo |
| `smp-mockup` | 1 | Tum mockup servisleri (SMSC + digerleri) |
| `smp-ingress` | 1 | HAProxy (PG/RMQ proxy) |
| `smp-secret` | 1 | HashiCorp Vault |
| `smp-mta` | 7 | SMPMTA (DaemonSet), TSA, Dragonfly |
| `smp-observability` | 20 | Prometheus, Grafana, ES, Kibana, Jaeger, OTel, APM Server |
| `smp-devsecops` | 6 | Fortify SSC, SonarQube, PostgreSQL, MSSQL, GitLab Runner |
| `smp-delivery` | 9 | ArgoCD GitOps |
| `smp-sre` | 1 | SRE araclari |

---

## 5. Domain & URL + Mini Topology

### Topology
```
[ External Client ]
         |
         v
[ DEV-X-APGW-01 @ 10.111.68.82 ]  <-- API Gateway (reverse proxy, TLS)
         |
         v
[ K8s Ingress Nginx @ Worker NodePort 30080 ]  <-- smp-ui-root-ingress, smp-api-ingress, ...
         |
         v
[ K8s Services / Pods (smp-api, smp-worker, smp-ui, ...) ]
         |
         v
[ Data Layer VMs: PostgreSQL, MongoDB, Redis, RabbitMQ, Kafka, IBM MQ, MSSQL, Oracle, ClickHouse, Spark, SeaweedFS ]
```

### Domain Routing
| Kullanim | Domain | Backend |
|----------|--------|---------|
| UI | `dev-app.aka.sm` | smp-ui-root-ingress -> smp-ui.smp-ui:8080 |
| API | `dev-api.aka.sm` | smp-api-ingress / smp-api-regex-ingress (smp-api ns) + smp-router-api-dev-api-ingress (smp-router ns) `/router/swagger` icin |
| Router | `dev-r.aka.sm` | smp-router umbrella (smp-router ns) — 13 ingress: tracking pixel `/r/opener`, click handler, kisa form `/s,c,u,hv,pv,fv,j`, uzun form `/shrt,click,unsubscribe,htmlview,mpushhtmlview,formview,junk,read`, mobil `/m,/mobile`, prefix-strip `/ui/(campaignrouter\|router)` |
| Demo | `dev-demo.aka.sm` | smp-websdkdemo |

> API Gateway HTTPS/443'ten public request alir, internal K8s Ingress'e (NodePort 30080) proxy'ler. Dogrudan NodePort erisimi sadece admin/debug icindir.

---

## 6. Services

> K8s URL format: `service.namespace:port` (FQDN: append `.svc.cluster.local`)
> Tum external URL'ler worker node IP `10.111.46.61` uzerinden (DNS olmadigi durumda).

### 6.1 Platform & API

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Platform UI | `http://dev-app.aka.sm/ui/account/login` | `smp-ui.smp-ui:8080` | - | - |
| Common Swagger | `http://dev-api.aka.sm/common/swagger/index.html` | `smp-common-api.smp-api:5036` | - | - |
| WebSDK Demo | `http://dev-demo.aka.sm/wsdk/` | `smp-websdkdemo.smp-demo` | - | - |

### 6.2 K8s Management

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Rancher | `https://10.111.46.61:31843` | - | `admin` | `NmRyDnEuRojUKRB5fDKpREC8` (vault: `smp/admin_ui/rancher`, k8s: `cattle-system/rancher-admin-password` — chart bootstrap Job) |
| ArgoCD | `http://10.111.46.61:31080` | `argocd-server.smp-delivery:80` | `admin` | `jN7quqJPFWCXA9is` (vault: `smp/admin_ui/argocd`) |
| Hubble UI | `http://10.111.46.61:31235` | `hubble-ui.kube-system:80` | - | noauth |

### 6.3 Observability (`smp-observability` namespace)

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Grafana | `http://10.111.46.61:32080` | `kube-prometheus-grafana.smp-observability:80` | `admin` | `SmDev2027!Grafana` (vault: `smp/admin_ui/grafana`) |
| Prometheus | `http://10.111.46.61:31777` | `kube-prometheus-kube-prome-prometheus.smp-observability:9090` | - | noauth |
| Elasticsearch | `http://10.111.46.61:30909` | `elasticsearch-nodeport.smp-observability:9200` | `elastic` | `1SmMP27cOSBv3L7COGOJXnZS` |
| Kibana | `http://10.111.46.61:30602` | `kibana-nodeport.smp-observability:5601` | `elastic` | `1SmMP27cOSBv3L7COGOJXnZS` |
| Jaeger UI | `http://10.111.46.61:31388` | `jaeger-nodeport.smp-observability:16686` | - | noauth |
| APM Server (agent endpoint) | `http://10.111.46.61:31200` | `apm-server.smp-observability:8200` | - | noauth (agent data ingestion, UI degil) |
| APM UI (Kibana) | `http://10.111.46.61:30602/app/apm` | `kibana-nodeport.smp-observability:5601/app/apm` | `elastic` | `1SmMP27cOSBv3L7COGOJXnZS` |
| OTel Collector gRPC | `10.111.46.61:32417` | `otel-collector-opentelemetry-collector.smp-observability:4317` | - | - |
| OTel Collector HTTP | `10.111.46.61:32418` | `otel-collector-opentelemetry-collector.smp-observability:4318` | - | - |

### 6.4 Security & DevSecOps (`smp-devsecops` namespace)

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Vault | `http://10.111.46.61:30820` | `vault.smp-secret:8200` | token | `hvs.wKoYVSzVENgdYtoluoqVFuuq` (root token, no expiry — 2026-05-11 recovery; mirror at smp/system/root_token) |
| GitLab CE (Archive) | `http://10.111.46.61:30950` (HTTP), `ssh://10.111.46.61:30022` (git SSH) | `gitlab.smp-devsecops:80` | `root` | Vault: `smp/admin_ui/gitlab_archive` (key: `password`); VSO sync -> K8s Secret `gitlab-admin-from-vault`. gitlab.com'dan migrate edilen arşiv projeleri için omnibus tek-pod (gitlab/gitlab-ce 18.11.2-ce.0). Bütün veri tek PVC altında /mnt/data; LFS dahil. smp-helm/smp-devsecops chart, sadece dev'de aktif (`gitlab.enabled=true`). |
| Fortify SSC | `http://10.111.46.61:30882/ssc` | `ssc.smp-devsecops:8080/ssc` | `admin` | `Xt5!nQv2mKp8Wz7#Jd4` (vault: `smp/admin_ui/fortify_ssc`) |
| Fortify CIToken | - | - | - | `ZTg5ZDk3NjMtMmU3MC00NGNiLTk2YzctZmYzMjMzYTVjMGI5` (decoded: `e89d9763-2e70-44cb-96c7-ff3233a5c0b9`, vault: `smp/admin_ui/fortify_ci`, expires 2027-05-04) |
| GitHub Runner PAT | - | - | - | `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` (admin:org scope, vault: `smp/admin_ui/github_runner`, no expiration) — `smp-dev-cluster` runner group, 3 ephemeral pod, smartmessage org-level |
| SonarQube | `http://10.111.46.61:30900` | `sonarqube.smp-devsecops:9000` | `admin` | `Bz6@rKp4wJn8Xt2` (vault: `smp/admin_ui/sonarqube`) |
| SonarQube Token | - | - | - | `sqa_75edbfe9758c29cba3c6280a7fed71ee9b179102` |
| MSSQL (Fortify DB) | `10.111.46.61:31435` | `mssql.smp-devsecops:1433` | `sa` | `Rz8#kWm4vNp7Xs3!Lq9` (vault: `smp/admin_ui/mssql_fortify_sa`) |
| PostgreSQL (Sonar DB) | ClusterIP only | `postgresql.smp-devsecops:5432/sonarqube` | `sonarqube` | `Hv3@rLn6kWx9Qp2!Mz8` |

### 6.5 Infrastructure (Ingress & Messaging)

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| HAProxy Stats | `http://10.111.46.61:30989` | `haproxy.smp-ingress:8989` | `admin` | `Nx7$vKm4pTr9Wz3` (vault: `smp/admin_ui/haproxy_stats`) |
| HAProxy - PG Primary | `10.111.46.61:30502` | `haproxy.smp-ingress:5002` | `odc` | `lS8!i1Xd1Bu895` |
| HAProxy - PG Replica | `10.111.46.61:30503` | `haproxy.smp-ingress:5003` | `odc` | `lS8!i1Xd1Bu895` |
| HAProxy - RMQ SSL | `10.111.46.61:30671` | `haproxy.smp-ingress:5671` | `smartmessage` | `bk2ygVcQRPg69DDH` |
| HAProxy - RMQ NoSSL | `10.111.46.61:30672` | `haproxy.smp-ingress:5672` | `smartmessage` | `bk2ygVcQRPg69DDH` |
| RabbitMQ Mgmt (SSL) | `https://10.111.46.61:31671` | `haproxy.smp-ingress:15671` | `smartmessage` | `bk2ygVcQRPg69DDH` |
| RabbitMQ Mgmt (NoSSL) | `http://10.111.46.61:31672` | `haproxy.smp-ingress:15672` | `smartmessage` | `bk2ygVcQRPg69DDH` |
| Campaign XSMTPListener | `10.111.46.61:30806/30815/30816/32576` | `smp-campaign-wrk-xsmtplistener.smp-worker` | - | - |
| API Gateway | `10.111.68.82` | VM (DEV-X-APGW-01), ESXi 82 | - | - |
| Kafka | `10.111.46.108:9092` | VM (DEV-X-KFKA-01) | - | - |
| Kafka UI | `http://10.111.46.108:8080` | VM (DEV-X-KFKA-01) | - | noauth |
| IBM MQ | `10.111.46.107:1414` | VM (DEV-X-IBMQ-01), QM: `SMP.QM`, Channel: `SMP.SVRCONN` (app) / `SMP.ADMIN.SVRCONN` (admin) | `mqadmin` / `mqapp` | (ansible secret — `/data/ibmmq/` icinde) |
| IBM MQ Web Console | `https://10.111.46.107:9443/ibmmq/console` | VM (DEV-X-IBMQ-01) | `mqadmin` | (ansible secret) |

### 6.6 SMP MTA (`smp-mta` namespace)

| Component | External URL / Port | K8s URL | User | Password |
|-----------|---------------------|---------|------|----------|
| SMPMTA SMTP | `10.111.46.61/62/63:25` (hostNetwork, DaemonSet her worker'da) | - | - | - |
| SMPMTA HTTP API | ClusterIP only | `smpmta.smp-mta:8000` | - | - |
| MTA Management — admin (RBAC role: admin)        | `http://10.111.46.61:30880` | `smp-mta-management.smp-mta:5080` | `admin`    | `SmMta2027!Admin` (vault: `smp/admin_ui/mta_management.admin_password`) |
| MTA Management — operator (RBAC role: operator)  | (same)                      | (same)                            | `operator` | `SmMta2027!Op` (vault: `…mta_management.operator_password`) |
| MTA Management — viewer (RBAC role: viewer)      | (same)                      | (same)                            | `viewer`   | `SmMta2027!View` (vault: `…mta_management.viewer_password`) |
| MTA Management API client (svc account, role:api) | (same)                      | (same)                            | `smp-api`  | `SmMta2027!Api` (vault: `…mta_management.api_password`) — server-to-server, UI'a basit auth ile login için kullanılmaz |
| TSA (Traffic Shaping) | ClusterIP only | `smpmta-tsa.smp-mta:8008` | - | - |
| Dragonfly (MTA Redis) | `10.111.46.61:31379` | `dragonfly-nodeport.smp-mta:6379` | - | `cozavAwEjicDreeezH0D` |

### 6.7 Mockup Servisleri (`smp-mockup` namespace)

| Component | External URL / Port | K8s URL | User | Password |
|-----------|---------------------|---------|------|----------|
| SMSC Mockup UI | `http://10.111.46.61:30088` | `smp-mockup-smsc.smp-mockup:88` | - | noauth |
| SMSC Mockup SMPP | `10.111.46.61:30775` | `smp-mockup-smsc.smp-mockup:2775` | `smppclient1` | `password` (vault: `smp/admin_ui/smsc_mockup_smpp`) |

### 6.8 Harici VM Servisleri (Data Layer)

| Component | External URL / Port | Host (VM) | User | Password |
|-----------|---------------------|-----------|------|----------|
| MongoDB | `10.111.46.101:27017` | DEV-X-MONG-01 | `odc` | `46xE+aJ(7Cl<` |
| Redis (app) | `10.111.46.102:6379` | DEV-X-RDIS-01 | - | `TLZWInNxgCfhkym63d6OiJHI` |
| RabbitMQ (direkt) | `10.111.46.103:5672/5671` | DEV-X-RBMQ-01 | `smartmessage` | `bk2ygVcQRPg69DDH` |
| RabbitMQ Mgmt (direkt) | `http://10.111.46.103:15672` | DEV-X-RBMQ-01 | `smartmessage` | `bk2ygVcQRPg69DDH` |
| PostgreSQL (direkt) | `10.111.46.105:5432` | DEV-X-PSQL-01 | `odc` | `lS8!i1Xd1Bu895` |
| MSSQL | `10.111.46.104:1433` | DEV-X-MSQL-01 | `sa` | `TestMssql2026!Str0ng` (vault: `smp/admin_ui/mssql_default`) |
| Oracle (TCP) | `10.111.46.106:1521` | DEV-X-ORCL-01 | `system` (SID: `FREE`, PDB: `FREEPDB1`) | `DevOracle2027_safe` (vault: `smp/admin_ui/oracle_system`) |
| Oracle (TCPS/SSL) | `10.111.46.106:1522` | DEV-X-ORCL-01 | `system` | `DevOracle2027_safe` (vault: `smp/admin_ui/oracle_system`, wallet: `/opt/oracle/wallet`) |
| ClickHouse (Native) | `10.111.46.111:9000` | DEV-X-CLCH-01 | `admin` | `Nk7mTz4wLp9xRv3B` (vault: `smp/admin_ui/clickhouse`) |
| ClickHouse (Play UI) | `http://10.111.46.111:8123/play` | DEV-X-CLCH-01 | `admin` | `Nk7mTz4wLp9xRv3B` (vault: `smp/admin_ui/clickhouse`) |
| Spark Master UI | `http://10.111.46.110:8080` | DEV-X-SPRK-01 | - | noauth |
| Spark History | `http://10.111.46.110:18080` | DEV-X-SPRK-01 | - | noauth |
| Spark Endpoint | `spark://10.111.46.110:7077` | DEV-X-SPRK-01 | - | - |
| SeaweedFS Master | `http://10.111.46.120:9333` | DEV-X-SWFS-01 | - | noauth |
| SeaweedFS S3 | `http://10.111.46.120:8333` | DEV-X-SWFS-01 | `swfs_admin` / `swfs_app` | `changeme` / `changeme` (placeholder — rotate) |
| Dragonfly (shared) | `10.111.46.121:6379` | DEV-X-DRGF-01 | - | `DragonflyDev2026` |
| NFS Server | `10.111.46.90:/data/nfs/dev-smp` | DEV-X-NFSS-01 | - | - |
| SFTP | `sftp://10.111.68.81:22` | DEV-X-SFTP-01 | - | - |

---

## 7. Vault (`smp-secret` namespace)

| Key | Value |
|-----|-------|
| External URL | `http://10.111.46.61:30820` |
| K8s URL | `http://vault.smp-secret.svc.cluster.local:8200` |
| Root Token (no expiry) | `hvs.wKoYVSzVENgdYtoluoqVFuuq` (mirror at `smp/system/root_token`; v2 written 2026-05-11 recovery) |
| App Scoped Token (smp-app policy, 720h periodic) | `hvs.CAESIMPwx-Ihu2dbdWKKr1GzZPXd2gAF8kDBTL0CUBxbaPuyGh4KHGh2cy40NkMzSHF6Nzk4bm5XWjhDRTFQYmhnc1g` (path: `smp/system/app_token` v2; K8s Secret: `vault-token-secret/data.token` per app namespace; chart-managed via `smp-helm/{smp-api,smp-worker,smp-ui,smp-router,smp-chart}/values-postgre-dev.yaml::global.vaultTokenBase64`; policy = KV-RO `smp/data/*` + `smp/metadata/*` + `pki_int/issue/kestrel-app` update — VaultPki framework calls this path) |
| Eski tokens (geçersiz — wipe/rekey sonrası rotate) | ~~`hvs.8K7aIWnEyeAgs8UyMdP39HhT`~~, ~~`hvs.gDRgs2QE5W9n24lV6LKMSpzB`~~, ~~`hvs.tN1wUwe6o3YSVBVCsk3w0PKJ`~~, ~~`hvs.cVSpgqILYerrVJaWsWFsGrwO`~~, ~~`hvs.CAESIOLpnS01X_ivn54PkK33j6ya034TfBJCdLH18N4OVhPRGh4KHGh2cy5nS3g1dkFzUUZ6VlNNWkVxVERBUFhpTmI`~~ |
| Version | 1.21.4 |
| Storage | **Raft (HA, 3-pod StatefulSet)** |
| Topology | vault-0 leader + vault-1/2 voter follower |
| KV Engine | `smp/` (v2), flat path: `smp/data/<tech>_<configname>` |
| Smp-app Policy | `smp/data/*` + `smp/metadata/*` (recursive read), `pki/*` + `pki_int/*` |
| PKI Engines | `pki/` (Root CA, 10y) + `pki_int/` (Intermediate CA, 5y) |
| AppRole | role `ansible-pki` |
| AppRole role_id | `7b7f16bc-5809-947c-656f-380b93dc63b0` |
| AppRole secret_id | `7ebff185-7176-a6dd-1d43-1eb3fa57f5b0` |
| Seal Type | Shamir (5 shares, threshold 3) |

> **2026-04-25 migration**: Legacy 1-pod kubectl-applied Deployment (file backend, NFS PVC) → chart-managed 3-pod StatefulSet HA Raft (longhorn PVC). Fresh init produced new keys + root token; KV data restored from backup; PKI re-bootstrapped via `playbooks/vault-bootstrap.yml` (new Root + Intermediate CA, 7 PKI roles). Old token + unseal keys NO LONGER VALID. ArgoCD-managed via `customers/dev/smp-delivery/vault.yaml`.

### Unseal Keys (5/3 Shamir)
> **2026-05-11 third recovery**: Accidental `vault operator rekey -init` (rekey komutu, validation sananlık) shamir share'leri kaybetti. KV export + raft snapshot ile recovery, fresh init: new root token + new unseal keys + KV restore + PKI/AppRole/K8s-auth bootstrap. **Önceki tüm keys + root token GEÇERSİZ** — sadece aşağıdaki keys + `hvs.wKoYV...` root token çalışır.

| # | Key |
|---|-----|
| 1 | `WBLtlWIXmqnxXlUwhDXZkz9P+alKDli2R0o4hZlkpKkO` |
| 2 | `8h+QSj8HJep+PX2sDUSfI7U7r3xvUmrpM7UU6FEswF0k` |
| 3 | `jtZYxN5keb26eR07twbO/LbWB6OvbHGxDZn3YwSPdCfZ` |
| 4 | `hVdeAtR5C94l00TKT+IxtLgOkeMJregK+mtTXf0udBt1` |
| 5 | `XymcFZeF/7+KamVXoqf/NAWfpsFF2vZVmNKEhrjGQMbU` |

### Vault Secrets (KV v2 — `smp/data/<key>`, flat lowercase)

> **2026-04-29 path migration:** Eski `smp/data/dev/Dev_*` formatı (env-segment + `Dev_` prefix) kaldırıldı. SmartMessage Framework MR !176/!177/!178 tüm provider'lar (Vault/AWS/Azure/Conjur) flat lowercase `smp/data/<tech>_<configname>` kullanıyor. Authoritative key listesi: `SecretConventionHelper.AllEntries[]`.

| Path | Key(s) | Password | Aciklama |
|------|--------|----------|----------|
| `smp/data/redis_default` | password | `TLZWInNxgCfhkym63d6OiJHI` | Redis DEFAULT |
| `smp/data/redis_mta` | password | `cozavAwEjicDreeezH0D` | Redis MTA (Dragonfly) |
| `smp/data/rabbit_default` | password | `bk2ygVcQRPg69DDH` | RabbitMQ DEFAULT |
| `smp/data/mongo_default` | password | `46xE+aJ(7Cl<` | MongoDB DEFAULT |
| `smp/data/mongo_history` | password | `46xE+aJ(7Cl<` | MongoDB HISTORY |
| `smp/data/mongo_audience` | password | `46xE+aJ(7Cl<` | MongoDB AUDIENCE |
| `smp/data/mongo_permission` | password | `46xE+aJ(7Cl<` | MongoDB PERMISSION |
| `smp/data/sql_default` | password | `lS8!i1Xd1Bu895` | PostgreSQL DEFAULT |
| `smp/data/sql_replica` | password | `lS8!i1Xd1Bu895` | PostgreSQL REPLICA |
| `smp/data/sql_common_default` | password | `lS8!i1Xd1Bu895` | PostgreSQL COMMON_DEFAULT |
| `smp/data/sql_common_replica` | password | `lS8!i1Xd1Bu895` | PostgreSQL COMMON_REPLICA |
| `smp/data/s3_default` | accessKey/secretKey/password | swfs_admin / `<vault_seaweedfs_admin_secret>` | SeaweedFS S3 |
| `smp/data/elastic` | password | `1SmMP27cOSBv3L7COGOJXnZS` | Elasticsearch (elastic user) — ECK auto-rotated 2026-04-27 |
| `smp/data/apgw_tls` | certificate/private_key/ca_chain | (GoDaddy `*.aka.sm` wildcard) | APGW frontend cert (vault-agent KV mode, hot-swap supported) |
| `smp/data/dev/Dev_Rabbit_Default` | password | `bk2ygVcQRPg69DDH` | **Compat**: JB-wrk Java (Spring Cloud Vault) — eski path, .NET artık okumuyor |
| `smp/data/dev/Dev_Redis_Default` | password | `TLZWInNxgCfhkym63d6OiJHI` | Compat (JB Java) |
| `smp/data/dev/Dev_Mongo_Default` | password | `46xE+aJ(7Cl<` | Compat (JB Java) |
| `smp/data/dev/Dev_Sql_*` | password | `lS8!i1Xd1Bu895` | Compat (JB Java) — 4 entry |

> **Compat layer:** JB-wrk Java app `Spring Cloud Vault` ile `smp/data/dev/Dev_<Tech>_<Config>` legacy konvansiyonunu okuyor. JB-wrk tamamen .NET'e migrate olana kadar bu eski path'ler aynı password'lerle duplicate olarak tutuluyor. .NET app'ler artık sadece flat path'ten okur.

### Stage 2 — Hierarchical path layout (seeded 2026-05-01, alias 30g)

`smp/data/<flat>` entry'ler `data_layer/` ve `certificates/` altına **kopyalandı** (read-only mirror). Eski flat path'ler **30 gün alias** olarak kalır; framework `SecretConventionHelper.AllEntries` `data_layer/<key>` kullanacak şekilde update edildikten sonra (smp.framework-repo MR, sonraki) eski flat path'ler silinir.

| Kategori | Path | İçerik |
|---|---|---|
| **Operator** | `smp/system/<key>` | root_token, app_token, ansible_pki_approle, vault_unseal_keys |
| **Cluster-wide** | `smp/infrastructure/<key>` | rke2_token, gitlab_deploy_token, vm_root/`<hostname>`, ssh_keys/thor, alertmanager_* |
| **TLS** | `smp/certificates/<key>` | apgw_tls (PFX bundles passwordless — no cert_password) |
| **UI Admin** | `smp/admin_ui/<key>` | grafana, rancher, argocd, prometheus, jaeger, longhorn, kibana, sonarqube, fortify_ssc, mssql_*, oracle_system, clickhouse, smsc_mockup_smpp, haproxy_stats |
| **App runtime** | `smp/data_layer/<key>` | sql_*, mongo_*, redis_*, rabbit_default, elastic, s3_default |
| **Identity** | `smp/identity/<key>` | api_ext_client_dev, client_sm_journey |
| Compat (legacy) | `smp/<key>` | data_layer mirror (Step 4b — middle-version framework) |
| Compat (oldest) | `smp/<env>/<Env>_<Tech>_<Config>` | data_layer mirror (Step 4c — only with `vault_seed_compat_env` set; UAT/PROD/ZRH legacy) |

> **DEV'de Step 4c uygulanmıyor** (env=dev compat'a ihtiyaç yok), ama legacy `smp/data/dev/Dev_*` entry'leri JB-wrk Java (Spring Cloud Vault) için manuel duplicate ediliyor. JB-wrk .NET'e migrate olunca bu path'ler silinir.

### Vault Admin / Identity / System Mirror (Stage 1.1, seeded 2026-05-01)

Operatör (UI) password'leri + OAuth client credentials + Vault self-reference Vault'ta da tutuluyor. Şu an **mirror** — DEV-ACCESS tablolarındaki plaintext'ler hâlâ canlı kaynak (helm chart values, K8s Secret). Stage 1.2'de VSO + helm `existingSecret` ile Vault tek source of truth olacak; o zaman bu tablolarda plaintext kolonu kaldırılır, `Vault Path` kolonu ile değiştirilir.

| Path | Mevcut tablo satırı |
|------|---------------------|
| `smp/admin_ui/rancher` | §6.2 Rancher |
| `smp/admin_ui/argocd` | §6.2 ArgoCD |
| `smp/admin_ui/grafana` | §6.3 Grafana |
| `smp/admin_ui/sonarqube` | §6.4 SonarQube |
| `smp/admin_ui/fortify_ssc` | §6.4 Fortify SSC |
| `smp/admin_ui/mssql_fortify_sa` | §6.4 MSSQL (Fortify DB) |
| `smp/admin_ui/haproxy_stats` | §6.5 HAProxy Stats |
| `smp/admin_ui/oracle_system` | §6.8 Oracle |
| `smp/admin_ui/clickhouse` | §6.8 ClickHouse |
| `smp/admin_ui/mssql_default` | §6.8 MSSQL |
| `smp/admin_ui/smsc_mockup_smpp` | §6.7 SMSC Mockup SMPP |
| `smp/identity/api_ext_client_dev` | §6.1 OAuth (CLIENT_SM_JOURNEY swagger bookmarklet'taki API_EXT) |
| `smp/identity/client_sm_journey` | engine + journey-builder env (SmpJourneyBuilder client_secret) |
| `smp/system/root_token` | §7 Admin Token (self-reference) |

Yeni 7 admin UI servisi (Hubble/Prometheus/Jaeger/Longhorn/Kafka UI/Spark UI/SeaweedFS UI) htpasswd basic-auth ile **Stage 1.2 sonrası** eklenecek (şu an `noauth`).


### Local Dev Vault Config
```json
"SecretProvider": {
  "Provider": "HashiCorpVault",
  "HashiCorpVault": {
    "Address": "http://10.111.46.61:30820",
    "Token": "gcm1:vault:N0Qit/hBKst2fb2n:xYZnqGiIEk8NRh/ZAUJmYfGKD7AHUloajnqwnA==:4A/c/O2CzLYXftABH5OZ6g==",
    "MountPoint": "smp"
  }
}
```

### APGW Frontend Cert — Vault-managed (vault-agent KV mode)

DEV APGW (10.111.68.82) frontend TLS cert artık ansible'dan ayrı tutuluyor; vault-agent daemonu Vault'tan otomatik çekiyor:

| | Detail |
|--|--------|
| Vault path | `smp/data/apgw_tls` |
| Keys | `certificate`, `private_key`, `ca_chain` |
| On-disk | `/etc/nginx/ssl/server.crt`, `server.key` (vault-agent yazar, root:nginx, 0644/0600) |
| Polling interval | 30s (`vault_agent_static_render_interval`) |
| Reload trigger | bundle JSON metadata.version değişince → atomic split + modulus check + `nginx -t && systemctl reload nginx` |

**Flow:**
1. **İlk kurulum** (`ansible-playbook playbooks/apigateway.yml`):
   - Phase 2.4: ansible-pki AppRole policy `smp/data/* + smp/metadata/*` read izni
   - Phase 2.5: bootstrap-vault-cert.yml — idempotent, Vault key yoksa:
     - `nginx_tls_cert_src` + `nginx_tls_key_src` inventory'de varsa → onları Vault'a yaz
     - Yoksa → 4096-bit self-signed wildcard üret, Vault'a yaz
   - Phase 3.5: vault-agent daemon kurulur (AppRole auth, 720h periodic token)

2. **Müşteri yeni cert verince** (sonraki rotation):
   ```bash
   vault kv put smp/apgw_tls \
     certificate=@new-cert.pem \
     private_key=@new-key.pem \
     ca_chain=@chain.pem
   ```
   ~30 saniyede vault-agent pickup → atomic swap → nginx reload. Ansible re-run yok, downtime sıfır.

**Cert'i Vault'tan görüntülemek:**
```bash
curl -sH "X-Vault-Token: hvs.wKoYVSzVENgdYtoluoqVFuuq" \
  http://10.111.46.61:30820/v1/smp/data/apgw_tls | jq -r '.data.data.certificate' | openssl x509 -noout -subject -dates -serial
```

---

## 8. Component Versions (LIVE K8s)

| Component | Version | Namespace | NodePort |
|-----------|---------|-----------|----------|
| RKE2 (K8s) | v1.35.2+rke2r1 | - | API: 6443 |
| Cilium (CNI) | v1.19.2 | kube-system | - |
| Hubble UI | v1.19.2 | kube-system | 31235 |
| CoreDNS | v1.14.1 | kube-system | - |
| Ingress Nginx | v1.14.3 (hardened3) | kube-system | HTTP: 30080, HTTPS: 30443 |
| Metrics Server | v0.8.1 | kube-system | - |
| ECK Operator | 3.3.2 | smp-observability | - |
| Elasticsearch | 8.18.0 (ECK) | smp-observability | 30909 |
| Kibana | 8.18.0 (ECK) | smp-observability | 30602 |
| Prometheus | v3.10.0 | smp-observability | 31777 |
| Grafana | 12.4.2 | smp-observability | 32080 |
| Jaeger | 2.16.0 | smp-observability | UI: 31388 |
| OTel Collector | 0.147.0 (contrib) | smp-observability | gRPC: 32417, HTTP: 32418 |
| APM Server | 8.x | smp-observability | 31200 |
| ArgoCD | v3.3.5 | smp-delivery | HTTP: 31080, HTTPS: 31443 |
| Vault | 1.21.2 | smp-secret | 30820 |
| SonarQube | Community (latest) | smp-devsecops | 30900 |
| Fortify SSC | 22.1.0 | smp-devsecops | 30882 |
| HAProxy | 3.3.5 | smp-ingress | 30989 |

---

## 9. Swagger OAuth Bookmarklet

Swagger sayfasinda calistir, OAuth formunu otomatik doldurur:

```
javascript:(function(){var f=function(id,v){var e=document.getElementById(id);if(e&&e.value!==v){var s=Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype,'value').set;s.call(e,v);e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}))}};f('oauth_username','ceren.budak1@smartmessage.com');f('oauth_password','Eu7lEi(f');f('client_id_password','API_EXT_CLIENT_DevAccount');f('client_secret_password','568eafb4663c4c728a01b3d400e9a58a')})();
```

---

## 10. Observability Topology

```
App --OTLP--> OTel Collector --> APM Server --> Elasticsearch (APM indices)
                              --> Jaeger (in-memory traces)
                              --> Prometheus (spanmetrics)
                              --> Elasticsearch (OTel native indices)
App --Serilog--> Elasticsearch (log indices)
```

---

## 11. kubectl Access

### From Master Node
```bash
ssh root@10.111.46.60
export KUBECONFIG=/etc/rancher/rke2/rke2.yaml
export PATH=$PATH:/var/lib/rancher/rke2/bin
kubectl get nodes
```

### From Local Machine
```bash
scp root@10.111.46.60:/etc/rancher/rke2/rke2.yaml ~/.kube/config
sed -i '' 's|https://127.0.0.1:6443|https://10.111.46.60:6443|' ~/.kube/config
kubectl get nodes
```

### Vault Unseal (pod restart sonrasi)
```bash
kubectl exec -n smp-secret vault-0 -- vault operator unseal <KEY_1>
kubectl exec -n smp-secret vault-0 -- vault operator unseal <KEY_2>
kubectl exec -n smp-secret vault-0 -- vault operator unseal <KEY_3>
```

---

## 12. Change Log

| Tarih | Versiyon | Degisiklik |
|-------|----------|------------|
| 2026-04-17 | v1.0 | Ilk surum. |
| 2026-04-17 | v1.1 | IBM MQ (1414/9443) ve Oracle 23ai (1521/TCP + 1522/TCPS) ansible ile kuruldu. MSSQL SA password eklendi (`TestMssql2026!Str0ng`). Oracle Wallet `/opt/oracle/wallet` (auto-login, CA+server cert+key imported). |
| 2026-04-18 | v1.2 | Kafka 4.0.0 native install + Vault PKI TLS (9093) + PLAINTEXT (9092). Queue katmani rebalance: RBMQ 8c/16G, KFKA 4c/8G, IBMQ 2c/4G. Oracle SYS/SYSTEM password `DevOracle2027!` -> `DevOracle2027_safe` (Oracle configure script `!` reddediyor). Tum 3 servis ansible idempotent failed=0. |
| 2026-04-25 | v1.3 | **Vault HA migration**: legacy 1-pod kubectl-applied Deployment (file backend, NFS PVC) -> chart-managed 3-pod StatefulSet HA Raft (longhorn). Yeni root token `hvs.WGi61ZyREB...`, yeni 5 unseal key, scoped app token `hvs.CAESIL1u...` (smp-app policy, 720h periodic). PKI yeniden bootstrap: pki/ Root CA (10y) + pki_int/ Intermediate CA (5y) + 7 PKI rolu + AppRole `ansible-pki`. 13 data host'a yeni intermediate-imzali cert deploy edildi (vault-certificates playbook). Eski "SmartMessage Sandbox Intermediate CA" gecersiz. ArgoCD-managed: `customers/dev/smp-delivery/vault.yaml`. |
| 2026-04-25 | v1.4 | **IBMMQ exporter** UP — 5 root cause fix: (1) Go MQ client TLS handshake bug -> non-TLS `SMP.METRICS.SVRCONN` channel (localhost-only, mqmetrics MCAUSER); (2) `MCAUSER('mqmetrics')` tek tirnak quote (UPPERCASE conversion bypass); (3) `AUTHINFO IDPWOS CHCKCLNT(NONE)` (exporter password yok); (4) `IBMMQ_PROMETHEUS_PORT=9157` env var (Viper config global.port silently ignored, default 2091); (5) `QMGR MAXHANDS(512)` (270+ queue monitoring icin yetersizdi). 514 ibmmq_* metric akiyor. smp-ansible/roles/{ibmmq,ibmmq-exporter,vault-certificates} idempotent fix yansitildi (smp-ansible!76). |
| 2026-04-27 | v1.5 | **Sifre senkronizasyonu**: live cluster ile uyumsuzluklar canli test edilip duzeltildi: (1) **Elasticsearch elastic** `Zufu3NDl4vhEyo4XmYFrYA2U` → `1SmMP27cOSBv3L7COGOJXnZS` (ECK auto-rotated, k8s secret `elasticsearch-es-elastic-user.elastic`'ten okundu, Vault KV `Dev_Elastic` da guncellendi). (2) **Fortify SSC admin** `SmFortify2024!K8sAdmin` → `Xt5!nQv2mKp8Wz7#Jd4` (k8s secret `fortify-secrets.ssc-admin-password`). (3) **MSSQL Fortify DB sa** `SmFortify2024!SqlAdmin` → `Rz8#kWm4vNp7Xs3!Lq9` (k8s secret `fortify-secrets.sa-password`). (4) **PG Sonar password** typo `Hf3@...` → `Hv3@...` (k8s secret `sonarqube-secrets.pg-password`). (5) **Dragonfly shared** `Mv7#zLn3kRx9Wp5` → `DragonflyDev2026` (live redis AUTH testi). (6) **Vault KV `Dev_Elastic_Default` ve `Dev_Elastic_Serilog`** rows kaldirildi (artik vault'ta yok). (7) PG admin user `smartmessage_dev_usr` inventory'de var ama live PG'de yok — drift uyarisi eklendi. Postgres-exporter unix-socket + `postgres` user'a alindi (smp-ansible MR !84/!85/!86), pg_up=1. |
