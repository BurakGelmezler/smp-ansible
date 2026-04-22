# ZRH Environment — Access Reference

**Version:** 2.0 | **Tarih:** 2026-04-22 | **Customer:** Zurich | **Ortam:** PROD | **DC:** Bulutistan (Y)

> **Hand-maintained** — `customer-docs` role tarafından YAZILMAZ (bkz. `customers/zurich/group_vars/all/main.yml` override).
> **VM envanteri + per-VM SSH root/thor passwords** icin `ZRH-VM-INVENTORY-v2.0.md` dosyasina bakiniz.
> Bu dosya uygulama / servis credential'lari icindir.

---

## 0. Ansible-Vault Password

```
Password: mGJsZdccfP3A3JBC
File:     ~/.config/ansible/zurich-vault-pass (local Mac, chmod 600)
```

Edit any encrypted file:
```bash
ansible-vault view customers/zurich/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

---

## 1. Cluster Info

| Key | Value |
|-----|-------|
| Environment | PROD |
| Customer | Zurich |
| K8s Distribution | **RKE2** v1.35.3+rke2r3 |
| Container Runtime | containerd 2.2.2-k3s1 (RKE2-bundled) |
| CNI | **Cilium + Hubble** (deployed via helm, RKE2 bundled canal skipped) |
| Ingress | ingress-nginx (RKE2 embedded) |
| Storage | **Longhorn** 1.9.1 (default StorageClass) — NFS decommissioned 2026-04-20 |
| OS | Rocky Linux 9.7 (Blue Onyx) |
| Kernel | 5.14.0-611.47.1.el9_7.x86_64 |
| Pod CIDR | `10.42.0.0/16` |
| Service CIDR | `10.43.0.0/16` |
| API Server | `https://192.168.74.50:6443` (kube-vip VIP) |
| Data-dir | `/mnt/data/rancher/rke2` (OS disk 37G yetersiz) |
| VLAN | 192.168.74.0/24 (PROD) + 10.12.9.0/24 (DMZ) |
| Kubeconfig | `~/.kube/zurich` (local Mac) |

---

## 2. Nodes

> VM root/thor sifreleri icin `ZRH-VM-INVENTORY-v2.0.md §1-3`.

| VM | IP | Role | vCPU | RAM |
|----|-----|------|------|-----|
| ZRH-Y-KUBM-01 | 192.168.74.40 | control-plane,etcd | 8 | 32 GB |
| ZRH-Y-KUBM-02 | 192.168.74.16 | control-plane,etcd | 8 | 32 GB |
| ZRH-Y-KUBM-03 | 192.168.74.41 | control-plane,etcd | 8 | 32 GB |
| ZRH-Y-KUBW-01 | 192.168.74.17 | worker | 32 | 128 GB |
| ZRH-Y-KUBW-02 | 192.168.74.18 | worker | 32 | 128 GB |
| ZRH-Y-KUBW-03 | 192.168.74.19 | worker | 32 | 128 GB |

**Control Plane VIP:** `192.168.74.50` (kube-vip, `ens33`)

---

## 3. RKE2 Node Token
```
5f1da65a9cfabf52f716eb262076870fcb9a46f7e59523c2
```
Kaynak: `/etc/rancher/rke2/config.yaml` (tum node'larda).
vault.yml: `vault_rke2_token`.

---

## 4. Namespace Yapisi

| Namespace | Amac | Deploy | Durum |
|-----------|------|--------|-------|
| `kube-system` | K8s core + kube-vip (control plane HA) + **Cilium CNI** | RKE2 + Cilium helm | ✅ |
| `cilium-secrets` | Cilium mTLS / Hubble cert | Cilium helm | ✅ |
| `cattle-system` | **Rancher** cluster management UI + cert-manager | Helm — `smp-helm/rancher-chart` | ✅ |
| `smp-secret` | **HashiCorp Vault HA (Raft, 3 pod)** | Helm — `smp-helm/vault-chart` (wraps hashicorp/vault) | ✅ |
| `smp-observability` | ECK ES + Kibana + Jaeger + Prometheus + Grafana + APM + OTel + Heartbeat | Helm — cok chart (bkz. §6.3) | ✅ |
| `smp-ingress` | **HAProxy** (PG Patroni + RMQ clients icin iç LB) | Helm — `smp-helm/haproxy-chart` | ✅ |
| `smp-api` | SMP REST API servisleri (12 pod) | Helm — `smp-helm/smp-api-chart` | ✅ |
| `smp-worker` | SMP background worker'lar (16 pod) | Helm — `smp-helm/smp-worker-chart` | ✅ |
| `smp-ui` | SMP Web UI (Router UI + Platform UI) | Helm — `smp-helm/smp-ui-chart` | ✅ |
| `longhorn-system` | Longhorn distributed block storage | Helm — `smp-helm/longhorn-chart` | ✅ |
| `smp-delivery` | **ArgoCD** (GitOps, app-of-apps `smp-platform-zurich`) | Helm — `argo/argo-cd` v7.6.12 | ✅ |
| `smp-devsecops` | Sonar/Fortify scanners | Helm (dev/uat pattern) | ⏳ Scope? |
| `smp-sre` | SRE tooling (sre-chart) | Helm — `smp-helm/sre-chart` | ⏳ Scope? |
| `smp-mta` | Mail Transfer Agent | Helm — `smp-helm/smp-mta-chart` | ⏳ Scope? |
| `smp-mockup` | Mockup services | Helm — `smp-helm/smp-mockup-chart` | ⏳ Scope? |

> **Not:** `smp-devsecops` / `smp-sre` / `smp-mta` / `smp-mockup` Zurich PROD'da
> henüz deploy edilmemiş — müşteri scope'una bağlı. `smp-delivery` ise bugün
> (2026-04-22) kuruldu; helm upgrade'ler artık git üzerinden ArgoCD ile sync.

---

## 5. Domain & URL + Mini Topology

### Topology
```
                  Internet
                     |
          [Customer Public DNS — §12]
          <customer-domain> -> 10.12.9.50 (NAT)
                     |
              ZRH-Y-APGW (keepalived A/P)
          10.12.9.10 / 10.12.9.11  VIP 10.12.9.50
                     |
                     v
        +------------------------------+
        |   RKE2 Cluster (192.168.74)  |
        |                              |
        |  kube-vip VIP 192.168.74.50  |
        |        :6443 (API)           |
        |                              |
        |  3 worker: 17/18/19          |
        |  NodePort services (§6)      |
        +------------------------------+
                     |
         +-----------+-----------+
         v                       v
   +-----------+          +------------------+
   | Data VMs  |          | SeaweedFS        |
   | 192.168   |          | 192.168.74.37    |
   | PSQL 20-22|          | master/volume/   |
   | MONG 23-25|          | filer/s3         |
   | RDIS 26-28|          +------------------+
   | RBMQ 29-31|
   | ETCD 32-34|
   +-----------+
```

### Domain Routing (customer-domain TBD)
> Musteri DNS hazir olana kadar NodeIP (`192.168.74.50` VIP veya `192.168.74.17`) uzerinden erisim.

| Public | Dahili | Servis |
|--------|--------|--------|
| `api.<customer-domain>` (TBD) | APGW VIP → smp-api ingress (includes `/identity/*` paths) | SMP REST API + OIDC |
| `app.<customer-domain>` (TBD) | APGW VIP → smp-ui-chart | SMP Web UI |
| `cdn.<customer-domain>` (TBD) | APGW VIP → SeaweedFS S3 (192.168.74.37:8333) | Media/CDN |
| `r.<customer-domain>` (TBD) | APGW VIP → smp-campaignrouter-api | Click/open tracking |

---

## 6. Services

> K8s URL format: `service.namespace:port` (FQDN: append `.svc.cluster.local`).
> External URL'ler VIP `192.168.74.50` uzerinden (VPN gerekli).

### 6.1 Platform & API

| Component | External URL (temp) | Customer URL (after DNS) | K8s URL | User | Password |
|-----------|---------------------|---------------------------|---------|------|----------|
| **Platform UI** | `http://192.168.74.50:32200` | `https://app.<customer-domain>/ui/account/login` | `smp-ui.smp-ui:8080` | - | - |
| **Router UI** | `http://192.168.74.50:32201` | `https://r.<customer-domain>/router` | `smp-router-ui.smp-ui:8080` | - | - |
| Common Swagger | - (cluster-internal until API Gateway) | `https://api.<customer-domain>/common/swagger/index.html` | `smp-common-api.smp-api:5036` | - | - |
| Identity (OIDC) | - | `https://api.<customer-domain>/identity/*` | `smp-identityserver-api.smp-api:5016` | - | - |

> **Temp NodePorts 32200 / 32201** are a stop-gap until Customer DNS + wildcard TLS are wired to APGW (§11).

### 6.2 K8s Management

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Rancher | `https://192.168.74.50:31443` (HTTP :31843 → HTTPS redirect) | `rancher.cattle-system:443` | `admin` | See bootstrap note |
| RKE2 API | `https://192.168.74.50:6443` | - | - | mTLS via kubeconfig |
| **ArgoCD** | `http://192.168.74.50:31180` (HTTPS `:31480`) | `argocd-server.smp-delivery:443` | `admin` | `yH-ks-ZZqKvDTI1C` |

> **ArgoCD** installed 2026-04-22 via `argo-cd` chart v7.6.12 in `smp-delivery` ns.
> Initial admin password in K8s secret `argocd-initial-admin-secret` — rotate after
> first login. App-of-apps at `smp-helm/customers/zurich/argocd/`:
> root `smp-platform-zurich` + children (`smp-api`, `smp-ui`, `smp-worker`,
> `haproxy`, `longhorn`). Tracking via annotation (`argocd-cm`:
> `application.instanceLabelKey=argocd.argoproj.io/instance`). Vault NOT managed
> by ArgoCD (installed directly from `hashicorp/vault`). Repo auth: GitLab
> deploy token in secret `smp-helm-repo` (label
> `argocd.argoproj.io/secret-type=repository`).

> **Rancher admin password (Zurich current state, 2026-04-22):** admin-password-set-job
> not yet run on Zurich → `rancher-admin-password` Secret yok. Currently using
> bootstrap password from vault.yml: `3/q+Io19ETgiu6Ug5+kIFZDQjX97okhq`.
> To pin: re-run `helm upgrade rancher smp-helm/rancher-chart` → job creates
> `rancher-admin-password` Secret in `cattle-system`. Then read with:
> ```
> kubectl -n cattle-system get secret rancher-admin-password \
>   -o jsonpath='{.data.password}' | base64 -d
> ```

### 6.3 Observability (`smp-observability` namespace)

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| Grafana | `http://192.168.74.50:32080` | `kube-prometheus-grafana.smp-observability:80` | `admin` | `ZrhProd2026!Grafana` |
| Prometheus | `http://192.168.74.50:31777` | `kube-prometheus-kube-prome-prometheus.smp-observability:9090` | - | noauth |
| Alertmanager | ClusterIP only | `kube-prometheus-kube-prome-alertmanager.smp-observability:9093` | - | noauth |
| **Elasticsearch** | `https://192.168.74.50:30909` | `elasticsearch-nodeport.smp-observability:9200` | `elastic` | `O6VujJGVUYUUM8EKOUWPsEe1` |
| Kibana | `http://192.168.74.50:30602` | `kibana-nodeport.smp-observability:5601` | `elastic` | `O6VujJGVUYUUM8EKOUWPsEe1` |
| Jaeger UI | `http://192.168.74.50:31388` | `jaeger-nodeport.smp-observability:16686` | - | noauth |
| **APM Server** | `http://192.168.74.50:31200` | `apm-server.smp-observability:8200` | - | noauth (data ingestion) |
| APM UI | `http://192.168.74.50:30602/app/apm` | same | `elastic` | same |
| Logs (Kibana) | `http://192.168.74.50:30602/app/observability-logs-explorer` | same | `elastic` | same |
| OTel Collector gRPC | `192.168.74.50:32417` | `otel-collector.smp-observability:4317` | - | - |
| OTel Collector HTTP | `192.168.74.50:32418` | `otel-collector.smp-observability:4318` | - | - |

### 6.4 Security (Vault) — `smp-secret` namespace

| Component | External URL | K8s URL | User | Auth |
|-----------|--------------|---------|------|------|
| Vault UI / API | `http://192.168.74.50:30820` | `vault.smp-secret:8200` | - | Root token / AppRole (§7) |
| Vault (active) | `http://192.168.74.50:30820` (via vault-active NodePort) | `vault-active.smp-secret:8200` | - | - |
| Vault (standby) | - | `vault-standby.smp-secret:8200` | - | - |

> **NodePort 30820** bakılı — `smp-helm/vault-chart` wrapper'da `server.service.type=NodePort/nodePort=30820` + activeService same (smp-helm!43, 2026-04-22).
> 30821 reserve TLS cluster-internal için.

### 6.5 Infrastructure (Ingress & Messaging)

HAProxy internal service `haproxy.smp-ingress.svc.cluster.local` (SMP API/Worker pod'lari buraya baglanir).

| Component | External URL | K8s URL | User | Password |
|-----------|--------------|---------|------|----------|
| HAProxy Stats | `http://192.168.74.50:30989/stats` | `haproxy.smp-ingress:8989` | `admin` | `ZrhH4pr0xyStats!2026` |
| **HAProxy — PG Primary** | `192.168.74.50:30502` | `haproxy.smp-ingress:5002` | `odc` | `zrh_odc_87439fd996ad60c8` |
| **HAProxy — PG Replica** | `192.168.74.50:30503` | `haproxy.smp-ingress:5003` | `odc` | `zrh_odc_87439fd996ad60c8` |
| **HAProxy — RMQ NoSSL** | `192.168.74.50:31337` | `haproxy.smp-ingress:5672` | `smartmessage` | `zrh_smp_f084b08aec61842c` |
| HAProxy — RMQ SSL | `192.168.74.50:30092` | `haproxy.smp-ingress:5671` | `smartmessage` | `zrh_smp_f084b08aec61842c` |
| **RabbitMQ Mgmt (NoSSL)** | `http://192.168.74.50:32293` | `haproxy.smp-ingress:15672` | `smartmessage` | `zrh_smp_f084b08aec61842c` |
| RabbitMQ Mgmt (SSL) | `https://192.168.74.50:32056` | `haproxy.smp-ingress:15671` | `smartmessage` | `zrh_smp_f084b08aec61842c` |
| Longhorn UI | `http://192.168.74.50:32088` | `longhorn-frontend.longhorn-system:80` | - | noauth (internal) |
| Nginx API Gateway | `10.12.9.50` (VIP) | VM (APGW-01/02 keepalived A/P) | - | - |

### 6.6 Harici VM Servisleri (Data Layer — direkt erisim)

> Uygulamalarin normal yolu HAProxy (6.5). Bu tablo DBA / debug icin direkt erisimdir.

| Component | External URL / Port | Host (VM) | User | Password |
|-----------|---------------------|-----------|------|----------|
| PostgreSQL (admin) | `192.168.74.20-22:5432` | PSQL-01/02/03 | `postgres` | `xuW6H9HfEC7aLjSZSNr0DW5U` |
| PostgreSQL (replication) | `192.168.74.20-22:5432` | PSQL-01/02/03 | `replicator` | `FZ1LLZfQ4fTVvJ1CBfs7yyQl` |
| PostgreSQL (app) | `192.168.74.20-22:5432` | PSQL-01/02/03 | `odc` | `zrh_odc_87439fd996ad60c8` |
| MongoDB (admin) | `192.168.74.23:27017` | MONG-01 | `admin` | `20qmQLGlzzedIEWD5Rrm3LVN` |
| Redis (plain) | `192.168.74.26:6379` | RDIS-01 master | - | `Z5KIWiynIp0dXNYaDBjRGw62` |
| Redis (TLS) | `192.168.74.26:6380` | RDIS-01 master | - | same |
| Redis Sentinel (plain) | `192.168.74.26-28:26379` | RDIS-01/02/03 | - | same |
| Redis Sentinel (TLS) | `192.168.74.26-28:26380` | RDIS-01/02/03 | - | same |
| RabbitMQ (admin) | `192.168.74.29:5672/5671` | RBMQ-01 | `admin` | `rhzpiRpAgXfvX1sL7HwExhDE` |
| RabbitMQ (app) | `192.168.74.29-31:5672/5671` | RBMQ-01/02/03 | `smartmessage` | `zrh_smp_f084b08aec61842c` |
| RabbitMQ Mgmt (direkt) | `http://192.168.74.29:15672` | RBMQ-01 | `admin` | `rhzpiRpAgXfvX1sL7HwExhDE` |
| etcd (Patroni DCS) | `192.168.74.32-34:2379` | ETCD-01/02/03 | - | (plain, internal) |
| Erlang cookie (RMQ cluster) | - | RBMQ nodes | - | `NIUVCHTDRNDWDQTSIPMO` |

### 6.7 SeaweedFS (S3-compatible, ZRH-Y-SWFS-01 @ 192.168.74.37)

| Component | External URL / Port | Access | User | Password |
|-----------|---------------------|--------|------|----------|
| Master | `http://192.168.74.37:9333` | cluster coordination | - | noauth |
| Volume | `http://192.168.74.37:8080` | raw chunks | - | noauth |
| Filer | `http://192.168.74.37:8888` | POSIX-like FS API | - | noauth |
| **S3 API** | `http://192.168.74.37:8333` | S3 endpoint (SMP media uploads) | `swfs_admin` | `tjyQ2Z48jDWgKVfzYNj3mJPmjpDRod` |
| S3 API (app) | same | limited IAM | `swfs_app` | `FmmY15vdU8iJAwGlZizqkfpYlSEvCp` |

---

## 7. Vault (`smp-secret` namespace)

| Key | Value |
|-----|-------|
| Address (external) | `http://192.168.74.50:30820` |
| Address (K8s internal) | `http://vault.smp-secret.svc.cluster.local:8200` |
| Seal | Shamir (5 keys, threshold 3) |
| HA | 3 pod Raft cluster (`vault-0/1/2`) — `vault-0` active (live-check: `kubectl -n smp-secret exec vault-0 -- vault status`) |
| Root Token | `hvs.o07egYExRU6GcCv38JExclmI` |
| Recovery | re-init #2 2026-04-20 (Longhorn PVC migration sonrasi yeniden bootstrap) |

### Unseal Keys (3 of 5 gerekli)
```
1) fKOx/JAu5u4z94nMW7ky6yxJ/Ot2NkouVL3eH7nfUoPg
2) iPKD0WXZP3lSuPerih0h/JY5NT9X6BM4GxlfKyNUfdQX
3) 6TJY4J+y5H+yHenR9/UfeaF63TPLYJPACzGMZ2WjVfp9
4) Rp29LaD2mZRb780Y1pvMG4eRWR4BJ2Y04RGwnOicW7et
5) k9OABq6ArKa1/KVEyTKKMp4xTD7K7Oktc/mEnj2v33Ym
```

### PKI (Intermediate CA — apps pull client cert at startup)
```
Engines:
  - pki/          Root CA      CN=SmartMessage Root CA
  - pki_int/      Intermediate CA  CN=SmartMessage Intermediate CA
Roles: data-server-only, data-cluster-svr-cli, data-client-only, ingress-tls, kestrel-app
```

### AppRole (pki-issue policy)
```
role_id:   63c4b2b1-7780-d161-cd55-c6ab8b76072d
secret_id: 7676a6cc-489c-66e3-7608-e04fc5fdf40a
policy:    pki-issue (capabilities=update on pki_int/issue/*)
```

### Unseal (pod restart sonrasi)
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
```
ansible-playbook -i customers/zurich/k8s.yml playbooks/vault-bootstrap.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

### AD Domain Leave (historical — devops@zurich.local)
```
Password: Master.23   (vault.yml → vault_ad_leave_password)
Kullanim: realm leave --user=devops zurich.local   (zaten uygulandi)
```

---

## 8. Component Versions (LIVE K8s — 2026-04-22)

| Namespace | Component | Image / Version |
|-----------|-----------|------------------|
| kube-system | RKE2 | v1.35.3+rke2r3 |
| kube-system | containerd | 2.2.2-k3s1 (RKE2-bundled) |
| kube-system | **Cilium** (CNI) | helm 1.19.3 (+ Hubble) |
| kube-system | ingress-nginx | RKE2 embedded |
| cattle-system | rancher | rancher v2.13.3 (chart) |
| cattle-system | cert-manager | v1.14.4 (chart) |
| smp-secret | vault | hashicorp/vault 1.21.2 (via smp-helm/vault-chart wrapper) |
| longhorn-system | longhorn | 1.9.1 |
| smp-observability | elastic-operator (ECK) | 3.1.0 |
| smp-observability | elasticsearch | 8.15.3 |
| smp-observability | kibana | 8.15.3 |
| smp-observability | apm-server | 8.18.0 |
| smp-observability | heartbeat | 8.18.0 |
| smp-observability | kube-prometheus-stack | chart latest |
| smp-observability | jaeger (all-in-one) | v2.17.0 / chart v4.7.0 |
| smp-observability | otel-collector-contrib | 0.147.0 |
| smp-ingress | haproxy | 3.3.5 |
| smp-api / smp-worker / smp-ui | smp-* | chart values-zurich.yaml (bkz. smp-helm customers/zurich/values/) |

---

## 9. kubectl Access

### From Master Node
```bash
ssh -i ~/.ssh/zurich_thor thor@192.168.74.40
sudo kubectl --kubeconfig=/etc/rancher/rke2/rke2.yaml get pods -A
```

### From Local Machine
```bash
ssh -i ~/.ssh/zurich_thor thor@192.168.74.40 "sudo cat /etc/rancher/rke2/rke2.yaml" \
  | sed 's|127.0.0.1|192.168.74.50|' > ~/.kube/zurich
chmod 600 ~/.kube/zurich
export KUBECONFIG=~/.kube/zurich
kubectl get nodes
```
> VPN uzerinden `192.168.74.50:6443` ulasilabilir olmali.

### Helm (master uzerinde, `/usr/local/bin/helm`)
```bash
ssh -i ~/.ssh/zurich_thor thor@192.168.74.40
helm list -A
```
Repo'lar: `elastic`, `rancher-stable`, `hashicorp`, `prometheus-community`, `jaegertracing`, `open-telemetry`, `jetstack`, `longhorn`, `cilium`.

---

## 10. Ansible Repo

```
smp-ansible/customers/zurich/
├── data.yml             # Data layer inventory
├── k8s.yml              # RKE2 cluster inventory
├── apigateway.yml       # DMZ Nginx inventory
├── host_vars/           # Per-VM root/thor passwords (ansible-vault encrypted)
├── docs/                # This MD + VM-INVENTORY + DELIVERY-REPORT
└── group_vars/
    ├── all/
    │   ├── main.yml     # Non-sensitive (DNS, timezone, TLS, HA flags, PKI endpoint)
    │   └── vault.yml    # ansible-vault encrypted (passwords, tokens, unseal keys, SMP creds)
    └── nginx.yml        # APGW override (cert_provider=static, VIP)
```

### Key'ler (vault.yml icinde)
```
vault_postgresql_admin_password  / vault_postgresql_replication_password
vault_mongodb_admin_password
vault_redis_password
vault_rabbitmq_admin_password    / vault_rabbitmq_erlang_cookie
vault_rancher_bootstrap_password
vault_root_token                 / vault_unseal_keys
vault_pki_approle_role_id        / vault_pki_approle_secret_id
vault_smp_pg_odc_password        / vault_smp_rmq_smartmessage_password
vault_seaweedfs_admin_secret    / vault_seaweedfs_app_secret
vault_rke2_token
vault_ad_leave_password
```

---

## 11. Customer Action Items (DNS + TLS)

Public DNS ve wildcard TLS musteri tarafindan saglanacak. Hazir olana kadar erisim VIP IP uzerinden.

### 11.1 Public DNS Kayitlari
Placeholder: `<customer-domain>` (orn. `smp.zurich.ch`).

| Kayit | Hostname | Hedef | Kullanim |
|-------|----------|-------|----------|
| A/CNAME | `api.<customer-domain>` | APGW VIP (NAT→10.12.9.50) | SMP REST API |
| A/CNAME | `app.<customer-domain>` | APGW VIP | SMP Web UI |
| A/CNAME | `cdn.<customer-domain>` | APGW VIP | CDN / SeaweedFS |
| A/CNAME | `r.<customer-domain>` | APGW VIP | Click/open tracking |

Wildcard alternatifi: `*.<customer-domain>` → APGW VIP.

### 11.2 Wildcard TLS Cert
Musteriden beklenen: `*.<customer-domain>` icin PEM dosyalari:
- `wildcard.<customer-domain>.crt`
- `wildcard.<customer-domain>.key`
- `wildcard.<customer-domain>.ca.crt`

Nginx APGW `group_vars/nginx.yml` uzerinden configure:
```yaml
nginx_tls_cert_src: "{{ playbook_dir }}/../certs/<customer-domain>/wildcard.crt"
nginx_tls_key_src:  "{{ playbook_dir }}/../certs/<customer-domain>/wildcard.key"
```

---

## 12. Roadmap (TODO)

- **ArgoCD deploy** — `smp-delivery` namespace, `smp-helm/customers/zurich/argocd/` app-of-apps pattern.
- **smp-helm consolidation** — tüm `values-zurich.yaml` dosyalarını `smp-helm/customers/zurich/values/` altına topla (şu an chart folder'larında dağınık).
- **Rancher admin-password-set-job** run — pin admin password into K8s Secret.
- **Cilium'u CNI olarak pekiştir** — `rke2_cni: cilium` ansible config doğru, deploy sağlıklı (live check: `kubectl -n kube-system get pods | grep cilium`).
- **Customer DNS + wildcard TLS** bekleniyor (§11).

---

## 13. Change Log

| Tarih | Değişiklik |
|-------|-----------|
| 2026-04-17 | RKE2 cluster up (5/5 Ready, data-dir /mnt/data), kube-vip VIP 192.168.74.50 |
| 2026-04-17 | Vault HA init (Root+Intermediate CA, AppRole), unseal reproducible via Ansible |
| 2026-04-17 | Data layer cert rotate (new CA, localhost SAN kaldirildi), PG/Mongo/Redis/RMQ restart |
| 2026-04-17 | smp-observability stack (ECK + Prom/Grafana + Jaeger + APM + OTel + Heartbeat) 19/19 Running |
| 2026-04-17 | Rancher deploy (cattle-system, NodePort 31843) |
| 2026-04-18 | HAProxy (smp-ingress) — Patroni + RMQ cluster routing |
| 2026-04-18 | PG `odc` + 7 `smp_zurich_prod_*` DBs; RMQ `smartmessage` + `smp_zurich_prod` vhost |
| 2026-04-18 | smp-api (12 pod), smp-worker (16 pod), smp-ui (2/2 Ready) deploy |
| 2026-04-18 | MD restructure: `ZRH-VM-INVENTORY` = VM creds, `ZRH-ACCESS` = app creds |
| 2026-04-19 | KUBM-03 (192.168.74.41) eklendi, 3-node control-plane Ready |
| 2026-04-19 | NFS HA denemesi başarısız — DRBD kmod Secure Boot tarafından reddedildi |
| 2026-04-20 | **Storage: NFS → Longhorn** (smp-helm/longhorn-chart, 3-replica, default SC) |
| 2026-04-20 | Tüm PVC (SMP + observability + Vault) Longhorn'a migrate edildi |
| 2026-04-20 | Vault re-init #2: yeni Root+Intermediate CA + AppRole; KV seed idempotent |
| 2026-04-20 | ZRH-Y-NFSS-01/02 decommission, nfs-csi StorageClass + driver kaldırıldı |
| 2026-04-20 | Rancher HTTPS NodePort 31443 eklendi + admin password pinning job (yet to run on ZRH) |
| 2026-04-21 | **Patroni replication incident** — psql-01/03 replica walreceiver düştü, leader pg_stat_replication boş. Root cause: wal_keep_size=1GB yetersiz, slot inactive WAL recycle edildi. Fix: `patronictl reinit smp-pg-prod zrh-y-psql-01/03 --force` → 3 node streaming, TL 3, lag 0 |
| 2026-04-22 | **Patroni WAL retention kalıcı fix** (smp-ansible!31 merged): `wal_keep_size 1GB→8GB`, `max_slot_wal_keep_size` new=32GB, `max_replication_slots 5→10`, `max_wal_size 2GB→8GB`. Apply: `playbooks/sql.yml --tags postgresql --limit postgresql` |
| 2026-04-22 | **Vault chart wrap** (smp-helm!43): `smp-helm/vault-chart` HashiCorp chart'ın wrapper'ı olarak rewrite edildi, NodePort 30820/30821 chart default'larında. Dev+UAT+ZRH values override dosyaları eklendi |
| 2026-04-22 | **Dev inventory auth** (smp-ansible!30): root+stale password → thor+`~/.ssh/dev-thor`. ZRH access doc Vault NodePort satırı eklendi |
| 2026-04-22 | MD restore — `ZRH-VM-INVENTORY` + `ZRH-ACCESS` v2.0 (ee9439c template conversion'da strip edilen v1.0 içeriği recover edildi) |
| 2026-04-22 | **Patroni WAL retention canlıya uygulandı** — DCS güncellendi (`wal_keep_size 1GB→8GB`, `max_slot_wal_keep_size: 32GB`, `max_replication_slots 5→10`, `max_wal_size 2GB→8GB`) + rolling restart (psql-01, psql-03, psql-02). Pending-restart flag'leri temizlendi, 3 node streaming lag 0 |
| 2026-04-22 | **ArgoCD deploy** — `smp-delivery` ns, `argo/argo-cd` v7.6.12 chart, NodePort 31180 (http) / 31480 (https). smp-helm/customers/zurich/argocd/ app-of-apps (root: `smp-platform-zurich` + children: smp-api, smp-ui, smp-worker, haproxy, longhorn). Tracking annotation-based. Repo auth via GitLab deploy token secret. Vault hariç (hashicorp/vault direct install, wrapper migration window bekliyor) |
| 2026-04-22 | **Repo rename** — `sm.ansible` → `smp-ansible` GitLab path değişikliği, naming consistency (smp-helm ile aynı). Eski URL redirect ~12 ay |
