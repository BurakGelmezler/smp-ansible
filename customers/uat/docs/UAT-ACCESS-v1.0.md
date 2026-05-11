# UAT Environment — Access Reference

**Version:** 1.0 | **Tarih:** 2026-04-30 | **Ortam:** UAT | **DC:** Doruk Net

> **Ortak bilgiler** icin `SHARED-DORUK-DC.md`. **VM envanteri + OS-level erisim** icin `UAT-VM-INVENTORY-v1.0.md`.

---

## 1. Cluster Info

| Key | Value |
|-----|-------|
| Environment | UAT (PROD-parite test cluster) |
| K8s Version | v1.35.3+rke2r3 |
| Container Runtime | containerd 2.2.2-k3s1 |
| CNI | Cilium v1.19.x + Hubble (eBPF, KubeProxy disabled) |
| OS | Rocky Linux 9.7 (Blue Onyx) |
| Kernel | 5.14.0-611.49.1.el9_7.x86_64 |
| Pod CIDR | 10.42.0.0/16 |
| Service CIDR | 10.43.0.0/16 |
| Control Plane VIP | `10.111.109.10` (kube-vip ARP, ens192) → `https://10.111.109.10:6443` |
| Internal NIC | ens192 (vmxnet3, Doruk DC) |
| Kubeconfig | `~/.kube/uat-doruk-config` (server: VIP) |

---

## 2. Nodes

> VM root/thor sifreleri ve OS hostname detaylari icin `UAT-VM-INVENTORY-v1.0.md`.

| VM | IP | Role | vCPU | RAM |
|----|-----|------|------|-----|
| UAT-X-KUBM-01 | 10.111.109.11 | control-plane,etcd | 4 | 8 GB |
| UAT-X-KUBM-02 | 10.111.109.12 | control-plane,etcd | 4 | 8 GB |
| UAT-X-KUBM-03 | 10.111.109.13 | control-plane,etcd | 4 | 8 GB |
| UAT-X-KUBW-01 | 10.111.109.14 | worker | 4 | 16 GB |
| UAT-X-KUBW-02 | 10.111.109.15 | worker | 4 | 16 GB |
| UAT-X-KUBW-03 | 10.111.109.16 | worker | 4 | 16 GB |

---

## 3. RKE2 Node Token

```
{{ vault_rke2_token — encrypted in customers/uat/group_vars/all/vault.yml }}
```

> Plaintext: `52c976ba48c3de80cb7549ceb7272e93a117bc85286a534ae1b6da8352d15cf9`
> Kaynak: `/var/lib/rancher/rke2/server/node-token` (master uzerinde)

---

## 4. Namespace Yapisi

> Tum ortamlarda namespace convention `smp-*` prefix'lidir. UAT'ta kube-system + smp-* + ek olarak observability/cattle-system/cert-manager/keda/longhorn-system/argocd.

| Namespace | Icerik |
|-----------|--------|
| `kube-system` | Cilium, Hubble, CoreDNS, Ingress Nginx, Metrics Server |
| `smp-api` | API servisleri (12 chart) |
| `smp-worker` | Worker/Consumer'lar (16 chart) |
| `smp-ui` | Router UI, Platform UI |
| `smp-mta` | SMPMTA + TSA + Dragonfly |
| `smp-mockup` | SMSC Mockup + diğer mockup'lar |
| `smp-ingress` | HAProxy (PG + RMQ proxy) |
| `smp-observability` | Prometheus, Grafana, Alertmanager, ECK (ES + Kibana), Jaeger, OTel |
| `smp-secret` | HashiCorp Vault HA (3-pod Raft, NodePort 30820) |
| `smp-delivery` | smp-platform-uat parent app marker |
| `smp-sre` | SRE workstation pod (smp-sre helm chart) |
| `smp-router` | smp-router umbrella |
| `smp-demo` | (rezerve) |
| `smp-devsecops` | (rezerve, UAT'ta DEV gibi Fortify/SonarQube yok) |
| `argocd` | ArgoCD GitOps |
| `keda` | KEDA Autoscaler |
| `cattle-system` | Rancher v2.13.x |
| `cert-manager` | cert-manager (Rancher dependency) |
| `longhorn-system` | Longhorn distributed block storage |

---

## 5. Domain & URL + Mini Topology

### Topology

```
[ External Client (Internet) ]
         |
         v
[ APGW VIP 10.111.46.219 → UAT-X-APGW-01/02 ]  ← Nginx + keepalived
         |  (vault-agent KV-mode cert: smp/data/apgw_tls)
         v
[ K8s ingress-nginx hostNetwork @ kube-vip 10.111.109.10:80/443 ]
         |
         v
[ K8s Services / Pods (smp-api, smp-worker, smp-ui, ...) ]
         |
         v
[ Data Layer VMs: PostgreSQL, MongoDB, Redis, RabbitMQ, SeaweedFS, Spark, etcd ]
```

### Domain Routing

| Kullanim | Domain | Backend |
|----------|--------|---------|
| UI | `uat-app.aka.sm` | smp-ui-root-ingress → smp-ui.smp-ui:8080 |
| API | `uat-api.aka.sm` | smp-api-ingress (smp-api ns) + smp-router-api ingress (smp-router ns) |
| Router | `uat-r.aka.sm` | smp-router umbrella ingress'leri |
| Demo | `uat-demo.aka.sm` | smp-websdkdemo (smp-demo ns, opsiyonel) |
| CDN | `uat-cdn.aka.sm` | APGW disk cache → SeaweedFS S3 ingress |

> APGW HTTPS/443 → public; internal K8s ingress (NodePort 30080/30443) → backend. Doğrudan NodePort erişimi sadece admin/debug içindir.

---

## 6. Services (NodePort via worker IP)

`kube-vip` control-plane mode — NodePort'lar **worker'larda** dinler. Her worker IP eşit. `$NODE` = `10.111.109.14` (KUBW-01) örneği.

### 6.1 K8s Management

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Rancher | `https://10.111.109.10:31843`) | `rancher.cattle-system:443` | `admin` | `tv0Hzc8zJLMOOPLumpmndTZ8` (vault: `smp/admin_ui/rancher`; chart bootstrap Job rotated; **TLS self-signed → Advanced/Continue**) |
| ArgoCD | `http://10.111.109.14:31080` (HTTPS `:31443`) | `argocd-server.smp-delivery:80` | `admin` | `anwKk8SeeJ5G3BSA` (vault: `smp/admin_ui/argocd`; rotated post-wipe) |
| Hubble UI | `http://10.111.109.10:31235` | `hubble-ui.kube-system:80` | - | noauth |
| Longhorn UI | NodePort yok (service.type=ClusterIP) | `longhorn-frontend.longhorn-system:80` | - | noauth |

### 6.2 Vault (`smp-secret` namespace)

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Vault API/UI | `http://10.111.109.10:30820` (NodePort her node) | `vault.vault:8200` | token (smp-app, scoped) | `hvs.CAESILfHi0Rykncnu21QTDb0TDT_A9TYKBGYYNj5enw1kY2BGh4KHGh2cy5ldk1WaFJSMjgxSElhSjJyNjNUQnRzY0o` (smp-app policy, KV-RO, 30d period, expires 2026-06-04). Root: `hvs.Q1FE8zmlxrrarGwJwptonpEg` (vault.yml::vault_root_token, no expiry — AKTİF, 2026-05-10 dogrulandi). Eski rotated: ~~`hvs.59hN3RnNOK2W4rpPxye7aFZT`~~. |

> Shamir 5/3 unseal keys + AppRole role_id/secret_id `customers/uat/group_vars/all/vault.yml::vault_unseal_keys / vault_pki_approle_*` (ayrıca `smp/system/ansible_pki_approle`).
> PKI: pki/ (Root CA 10y) + pki_int/ (Intermediate signed by Root) + 5 role (data-server-only, data-cluster-svr-cli, data-client-only, ingress-tls, kestrel-app).
> KV mounts: `smp/` (apgw_tls + app secrets), `smp-admin/` (password-manager).

### Vault Hierarchical Layout (Stage 1.1+2.1+3.1+3.2, seeded 2026-05-01)

UAT Vault'a DEV pattern'ı yansıtıldı:

```
smp/data/
├── admin_ui/        9 entry  (rancher, argocd, grafana, haproxy_stats placeholder
│                              + 5 placeholder: hubble_ui, prometheus, jaeger, longhorn, seaweed_ui)
├── data_layer/     13 entry  (alias: smp/data/<flat> 30g eski; elastic UAT'de boş)
├── certificates/    1 entry  (apgw_tls = *.aka.sm wildcard; PFX bundles passwordless)
├── infrastructure/  4 entry + vm_root/* (29 entry)
└── system/          4 entry  (root_token, app_token, ansible_pki_approle, vault_unseal_keys)
```

Mirror — UAT-ACCESS plaintext'ler kaynak; Vault rotation + ileride ansible runtime lookup için (DEV `zz-vault-runtime.yml` pattern UAT'ye sonraki MR ile yansıtılır).

`certificates/apgw_tls` UAT Vault'a seedlendi (`*.aka.sm` GoDaddy wildcard, DEV ile aynı cert, notAfter 2026-09-28). Vault-agent KV mode UAT APGW'da henüz açık değil (chart `customers/uat/apigateway.yml`'de `nginx_tls_use_vault_agent: false`); açıldığında DEV'deki gibi `vault kv put smp/certificates/apgw_tls @cert.pem ...` ile cert refresh repo commit gerektirmez.

### 6.3 Observability (`smp-observability` namespace) — LIVE credentials

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Grafana | `http://10.111.109.14:32080` | `kube-prometheus-grafana.smp-observability:80` | `admin` | `GCd!9o2E0KMaiG19Q2QH` (vault: `smp/admin_ui/grafana`) |
| Prometheus | `http://10.111.109.14:31777` | `kube-prometheus-kube-prome-prometheus.smp-observability:9090` | - | noauth |
| Alertmanager | ClusterIP | `kube-prometheus-kube-prome-alertmanager.smp-observability:9093` | - | noauth |
| Elasticsearch | `http://10.111.109.14:30909` | `elasticsearch-nodeport.smp-observability:9200` (ECK) | `elastic` | `zGV8445P8TLW4K0Vxp9dNXjb` (ECK auto-rotated 2026-05-05 wipe+reinstall) |
| Kibana | `http://10.111.109.14:30602` | `kibana-nodeport.smp-observability:5601` (ECK) | `elastic` | `zGV8445P8TLW4K0Vxp9dNXjb` (ECK auto-rotated 2026-05-05) |
| Jaeger UI | `http://10.111.109.14:31388` | `jaeger-nodeport.smp-observability:16686` | - | noauth |
| APM Server | `http://10.111.109.14:31200` | `apm-server.smp-observability:8200` | - | noauth (agent ingestion) |
| OTel Collector gRPC | `10.111.109.14:32417` | `otel-collector.smp-observability:4317` | - | - |
| OTel Collector HTTP | `10.111.109.14:32418` | `otel-collector.smp-observability:4318` | - | - |

> Şifre kaynakları (live read):
> - Grafana: `kubectl -n smp-observability get secret kube-prometheus-grafana -o jsonpath='{.data.admin-password}' | base64 -d`
> - Elastic: `kubectl -n smp-observability get secret elasticsearch-es-elastic-user -o jsonpath='{.data.elastic}' | base64 -d`

### 6.4 Infrastructure (Ingress & Messaging) — LIVE NodePort'lar

| Component | External URL | K8s URL | Vault KV / Source |
|-----------|--------------|---------|-------------------|
| HAProxy Stats | `http://10.111.109.10:30989` | `haproxy.smp-ingress:8989` | smp-ingress credentials |
| HAProxy → PG Primary | `10.111.109.10:30502` | `haproxy.smp-ingress:5002` | `Uat_Sql_Default` |
| HAProxy → PG Replica | `10.111.109.10:30503` | `haproxy.smp-ingress:5003` | `Uat_Sql_Replica` |
| HAProxy → RMQ SSL | `10.111.109.10:30671` | `haproxy.smp-ingress:5671` | `Uat_Rabbit_Default` |
| HAProxy → RMQ NoSSL | `10.111.109.10:30672` | `haproxy.smp-ingress:5672` | `Uat_Rabbit_Default` |
| RabbitMQ Mgmt (via HAProxy, SSL) | `https://10.111.109.10:31671` | `haproxy.smp-ingress:15671` | `Uat_Rabbit_Default` (NodePort cluster-out reachable degil → direkt VM IP kullan) |
| RabbitMQ Mgmt (via HAProxy, NoSSL) | `http://10.111.109.10:31672` | `haproxy.smp-ingress:15672` | `Uat_Rabbit_Default` (NodePort cluster-out reachable degil → direkt VM IP kullan) |
| Hubble UI | `http://10.111.109.10:31235` | `hubble-ui.kube-system:80` | noauth |
| API Gateway VIP | `https://10.111.46.219` (keepalived) | VM (UAT-X-APGW-01/02) | TLS via Vault KV `smp/data/apgw_tls` |

### 6.5 Harici VM Servisleri (Data Layer — direkt VM)

| Component | External URL / Port | Host (VM) | User | Password |
|-----------|---------------------|-----------|------|----------|
| PostgreSQL (Patroni leader) | `10.111.109.26:5432` (mevcut) | UAT-X-PSQL-03 | `postgres` / `odc` | vault: `Uat_Sql_*` |
| PostgreSQL (replicas) | 24/25/26 — Patroni REST `:8008/cluster` | UAT-X-PSQL-01/02/03 | - | - |
| MongoDB ReplicaSet | `10.111.109.21/22/23:27017` (`smp-rs-uat`) | UAT-X-MONG-01/02/03 | `admin` | vault: `Uat_Mongo_Default` |
| Redis | `10.111.109.27/28/29:6379` + Sentinel `:26379` | UAT-X-RDIS-01/02/03 | - | vault: `Uat_Redis_Default` |
| RabbitMQ (direkt) | `10.111.109.30/31/32:5671/5672` | UAT-X-RBMQ-01/02/03 | `admin` / `smartmessage` | vault: `Uat_Rabbit_Default` / `vault_smp_rmq_smartmessage_password` |
| RabbitMQ Mgmt (direkt) | `http://10.111.109.30:15672` | UAT-X-RBMQ-01 | `admin` | vault: `Uat_Rabbit_Default` |
| SeaweedFS S3 | `http://10.111.109.33/34/35:8333` (Master `:9333`, Filer `:8888`) | UAT-X-SWFS-01/02/03 | access_key + secret | vault: `vault_seaweedfs_admin_secret` / `_app_secret` |
| Spark Master UI | `http://10.111.109.36:8080` | UAT-X-SPRK-01 | - | noauth |
| Spark Master | `spark://10.111.109.36:7077` | UAT-X-SPRK-01 | - | - |
| etcd | `10.111.109.18/19/20:2379` (Patroni DCS) | UAT-X-ETCD-01/02/03 | - | client cert (Vault PKI) |

---

## 7. Vault (`vault` namespace)

| Key | Value |
|-----|-------|
| URL | `http://10.111.109.10:30820` |
| K8s URL | `http://vault.vault.svc.cluster.local:8200` |
| Root Token | `hvs.Q1FE8zmlxrrarGwJwptonpEg` (vault.yml::vault_root_token, no expiry — AKTİF, 2026-05-10 dogrulandi; mirror at `smp/system/root_token`) |
| App Scoped Token (smp-app policy, 720h periodic) | `hvs.CAESILfHi0Rykncnu21QTDb0TDT_A9TYKBGYYNj5enw1kY2BGh4KHGh2cy5ldk1WaFJSMjgxSElhSjJyNjNUQnRzY0o` (path: `smp/system/app_token`; K8s Secret: `vault-token-secret/data.token` per app namespace; chart-managed via `customers/uat/values/{smp-ui,_data-layer}.yaml::global.vaultTokenBase64`; expires 2026-06-04; policy = KV-RO `smp/data/*` + `smp/metadata/*` + `pki_int/issue/kestrel-app` update — UAT uses sandbox PFX baked-in so PKI path unused, kept for parity) |
| Eski tokens (geçersiz) | ~~`hvs.59hN3RnNOK2W4rpPxye7aFZT`~~ |
| Version | 1.21.4 |
| Storage | Raft (3 pod HA, vault-0/1/2) |
| KV v2 mounts | `smp/` (apgw_tls + app secrets, `smp/uat/Uat_*`) |
| PKI mounts | `pki/` (Root CA), `pki_int/` (Intermediate, signed by Root) |
| Auth | `approle` (`ansible-pki` role) + `token` |

### Unseal Keys (Shamir 5/3)

> **2026-05-10 update:** Vault re-init/rekey edildi (önceki keys gecersiz — sealed pod restart sonrası unseal `message authentication failed` veriyordu). Asagidakiler `customers/uat/group_vars/all/vault.yml::vault_unseal_keys` ile birebir uyumlu (canonical kaynak vault.yml — ansible-vault encrypted, password file `~/.config/ansible/uat-vault-pass`). Vault re-init/rekey yapildigi anda burayi vault.yml ile resync etmek zorunlu.

```
1: q+5m18s+M/nTwNl1saHL11+7ahhDQyd/VfegajxYpoQI
2: 7edC2V/DdA0tMm+PqPB5yQ892QQeokqTNOmAKacTnk8g
3: akBcd2RiWGJqlGnizvfnolAQ0tmPwMxhMUkow6Ibzgf0
4: 1wJ8yhtbn57dNnct8NdW24bs97Nkynd6Abafh2LAyptv
5: +7tCtLD4nAkPg9QhkdsO8xb/XHFCa3qVCDiIh2TMoUTE
```

Eski (gecersiz) keys ~~`3RKKmzZjYsFvJ53...`~~ ~~`f2gMAag0R/WT...`~~ ~~`0aonRTaotiW9...`~~ ~~`n1N4swIOdgTw...`~~ ~~`NGUi7dBrJktC...`~~ — re-init sonrasi kullanmayin.

### Root Token

```
hvs.Q1FE8zmlxrrarGwJwptonpEg
```

Eski (gecersiz): ~~`hvs.59hN3RnNOK2W4rpPxye7aFZT`~~

### AppRole (ansible-pki)

| Field | Value |
|-------|-------|
| `role_id` | `aece3af5-1155-5791-b6e6-b587afc7b800` |
| `secret_id` | `d9904a11-35c6-4341-758f-207fe390ea29` |

Eski role_id (gecersiz): ~~`69b8854a-1f42-61e2-ab4a-70591b817c8d`~~

> Tüm bilgiler `customers/uat/group_vars/all/vault.yml` (ansible-vault encrypted) içinde de mevcut.

### Pod restart sonrası unseal

```bash
KUBECONFIG=~/.kube/uat-doruk-config kubectl -n smp-secret exec vault-0 -- vault operator unseal <KEY_1>
KUBECONFIG=~/.kube/uat-doruk-config kubectl -n smp-secret exec vault-0 -- vault operator unseal <KEY_2>
KUBECONFIG=~/.kube/uat-doruk-config kubectl -n smp-secret exec vault-0 -- vault operator unseal <KEY_3>
```

---

## 8. Component Versions (LIVE K8s — 2026-05-06)

| Bileşen | Sürüm | Namespace | NodePort |
|---------|-------|-----------|----------|
| RKE2 | v1.35.3+rke2r3 | - | API: 6443 (VIP) |
| Cilium (CNI) | v1.19.2 | kube-system | - |
| Hubble UI | v1.19.2 | kube-system | 31235 |
| Hubble Relay | v1.19.2 | kube-system | - |
| KubeProxy | Disabled (Cilium KPR) | - | - |
| CoreDNS | (RKE2 default) | kube-system | - |
| Ingress Nginx | (RKE2 default, hostNetwork) | kube-system | HTTP: 30080, HTTPS: 30443 |
| Metrics Server | (RKE2 default) | kube-system | - |
| Longhorn | v1.11.1 (vendored chart bundle) | longhorn-system | UI: 32088 |
| Vault | 1.21.4 | smp-secret | 30820 |
| ArgoCD | 9.4.16 (chart) → ArgoCD v3.3.5 | smp-delivery | HTTP: 31080, HTTPS: 31443 |
| Rancher | v2.14.0 | cattle-system | HTTP: 31380, HTTPS: 31843 |
| KEDA | 2.19.0 | keda | - |
| ECK Operator | 3.3.2 | smp-observability | - |
| Prometheus / Grafana / Alertmanager | kube-prometheus-stack | smp-observability | 31777 / 32080 |
| Elasticsearch / Kibana | **9.3.3** (ECK managed) | smp-observability | 30909 / 30602 |
| Jaeger | v2.16.0 | smp-observability | 31388 |
| OTel Collector | contrib | smp-observability | 32417 (gRPC) / 32418 (HTTP) |
| HAProxy | 3.x | smp-ingress | 30989 (stats) |

> Live versions Rancher UI'dan veya `kubectl get pods -A -o jsonpath='{range .items[*]}{.spec.containers[*].image}{"\n"}{end}' | sort -u` ile teyit.

> **Rancher admin password rotation** — `helm install rancher` post-install Job (`admin-password-bootstrap-job.yaml`) bootstrap password'ünü ilk girişte rotate edip yeni 24-char random şifreyi `cattle-system/rancher-admin-password` secret'ına yazar. Operatör şifreyi şu komutla alır (manuel UI işi yok):
>
> ```bash
> kubectl -n cattle-system get secret rancher-admin-password \
>   -o jsonpath='{.data.password}' | base64 -d
> ```

---

## 9. Customer Action Items (Network)

UAT cluster bootstrap'i tamamlandı (29 VM + ansible + helm). Ancak APGW
DMZ subnet'inden K8s VLAN'a routing **DC core router'da eksik** (ansible
OS-level config yapar, L3 routing Doruk Net team görevi).

### Açılması gereken DC routing kuralı

| Field | Value |
|-------|-------|
| Source subnet | `10.111.68.0/24` (UAT APGW DMZ) |
| Destination subnet | `10.111.109.0/24` (UAT K8s VLAN) |
| Ports | TCP `80`, `443` (Nginx → kube-vip upstream) |
| Yön | bidirectional (response için) |

Açılana kadar: APGW Nginx reverse proxy upstream `https://10.111.109.10:443`'e timeout — `https://uat-app.aka.sm` boş cevap döner. DEV'de bu kural Doruk Net'te zaten mevcut (10.111.68.0/24 ↔ 10.111.46.0/24). UAT için yeni 3. subnet (10.111.109.0/24) eklenmesi gerek.

### DNS Records (AKAyM)

5 A kaydı (eğer henüz yoksa):

| Hostname | Target |
|----------|--------|
| `uat-api.aka.sm` | `10.111.46.219` (APGW VIP) |
| `uat-app.aka.sm` | `10.111.46.219` |
| `uat-r.aka.sm`   | `10.111.46.219` |
| `uat-cdn.aka.sm` | `10.111.46.219` |
| `uat-demo.aka.sm`| `10.111.46.219` |

> Bazı resolver'larda kayıtlar görünüyor (kullanıcının Mac'inde ping OK), bazılarında yok — public propagation bekleniyor olabilir.

---

## 10. kubectl Access

```bash
# Mac'ten direkt erişim — kubeconfig fetch edildi (server URL: VIP)
# NOT: server URL https://10.111.109.10:6443 olmalı (kube-vip VIP).
# Eski single-master (10.111.46.130) kubeconfig'i bayat — yenile:
#   ssh -i ~/.ssh/uat-thor thor@10.111.109.11 'sudo cat /etc/rancher/rke2/rke2.yaml' \
#     | sed 's|https://127.0.0.1:6443|https://10.111.109.10:6443|' > ~/.kube/uat-config
export KUBECONFIG=~/.kube/uat-config

kubectl get nodes
kubectl -n argocd get applications

# KUBM-01'den direkt (thor user)
ssh -i ~/.ssh/uat-thor thor@10.111.109.11
sudo -u thor kubectl --kubeconfig=/etc/rancher/rke2/rke2.yaml get nodes
```

---

## 11. Change Log

| Tarih | Versiyon | Degisiklik |
|-------|----------|------------|
| 2026-04-29 | v0.x | Tier 0 VM bootstrap (29 VM thor + per-host pwd + odcinfra cleanup + dnf+reboot). Tier 1 RKE2 install (6/6 nodes Ready, kube-vip ARP, Cilium+Hubble, Longhorn vendored). |
| 2026-04-30 | v1.0 | Tier 2 Vault HA + bootstrap (3-pod Raft, Shamir 5/3, PKI Root+Intermediate, 5 role, AppRole). Tier 3 Data Layer (etcd, Patroni HA, MongoDB RS, Redis Sentinel, RBMQ Khepri 4.2.5, SeaweedFS, Spark). Tier 4 APGW (vault-agent KV-mode cert) + ArgoCD bootstrap (chart 9.4.0) + smp-delivery parent-app + child apps (rancher, longhorn-system, elastic-operator, keda, kube-prometheus, smp-api/worker/ui/mta/mockup/observability/sre, haproxy, vault, smp-data-layer-rules). nfs-csi → longhorn cleanup global (94 dosya smp-helm). RBMQ + MongoDB + Nginx vendored RPM pattern (yum_repository PRIVATE-TOKEN bug fix). |
| 2026-05-01 | v1.1 | UAT pod recovery — 4 critical fix: (1) `nfs-utils` 6/6 node'a install (Longhorn ShareManager RWX zorunlu, ansible `roles/kubernetes/tasks/prereqs.yml` eklendi); (2) master taint `node-role.kubernetes.io/control-plane=:NoSchedule` (workload pod'lar master'lara düşmesin — ansible template'da zaten vardı, live cluster'a uygulandı); (3) chart values registry switch: `platform-artifacts` mirror → `development-team` CI registry (mirror sync tutmuyor, sparse tags, 404 fail; tek satır root fix `common/values-data-layer-uat.yaml`); (4) image.tag senkronizasyonu DEV → UAT (registry rotation, ~90 tag bumped, smp-api/worker/mockup); xSMTPListener Service NodePort revert (SMPMTA hostNetwork :25 ile çakışma, ingress-nginx tcp-services pattern uygulanamaz — `30806/30816/30815` NodePort katmanı geri geldi). |
| 2026-05-05 | v1.2 | ECK rolling upgrade ES + Kibana 8.19.14 → **9.3.3** (chart-managed). ECK auto-rotated `elastic` user password (`zGV8445P8TLW4K0Vxp9dNXjb`). Heartbeat pod restart picked up new pwd. UAT cluster wipe + reinstall completed. Rancher v2.13 → **v2.14.0**. Longhorn worker disks 200→300GB (`/mnt/data` 187→285GB) for ES storage. |
| 2026-05-06 | v1.3 | Doc refresh vs live cluster — passwords (Elastic + ArgoCD post-wipe rotation), versions (Rancher v2.14, ECK 3.3.2, ArgoCD chart 9.4.16, ES/Kibana 9.3.3, Jaeger v2.16.0). VSO chart bootstrap key fix (smp-helm !292): `namespaces:` → `vaultBootstrapNamespaces:` parity. UAT Vault `smp/admin_ui/{argocd,grafana,rancher}` live K8s Secret degerleri ile yeniden seed edildi (drift fix — eskiden bootstrap random degerler kalmisti, doc + Vault + live K8s Secret artik tek noktada). |
