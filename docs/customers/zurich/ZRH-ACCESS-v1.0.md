# ZRH Access v1.0

**Customer:** Zurich
**Environment:** PROD (Canlı Doğrulandı)
**Last Updated:** 2026-04-17

> 🔐 Tüm credentials `inventory/customers/zurich/group_vars/all/vault.yml` içinde ansible-vault ile şifreli. Vault password 1Password'de (`sm.ansible/zurich-vault-password`).

---

## 1. VPN

Zurich infra'ya erişim için **SSL VPN** bağlantısı zorunlu.

---

## 2. SSH Admin

### thor (günlük ops)
```bash
ssh -i ~/.ssh/zurich_thor thor@<ip>
# Passwordless sudo otomatik
```

### root (break-glass)
```bash
ansible-vault view inventory/customers/zurich/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass | grep root_password

ssh -i ~/.ssh/zurich_rsa root@<ip>
```

---

## 3. Kubernetes

```
Cluster:  Kubeadm 1.35.4
CNI:      Calico v3.29.3 (VXLANCrossSubnet)
Runtime:  containerd 2.2.3
Pod CIDR: 10.244.0.0/16
Svc CIDR: 10.96.0.0/12
VIP:      192.168.74.50:6443 (kube-vip ARP)
```

### Kubeconfig
Her master'da `/etc/kubernetes/admin.conf`. Mac'e çekmek için:
```bash
ssh -i ~/.ssh/zurich_thor thor@192.168.74.40 "sudo cat /etc/kubernetes/admin.conf" > ~/.kube/zurich
export KUBECONFIG=~/.kube/zurich
# VIP 192.168.74.50 VPN'den erişim
kubectl get nodes
```

### Helm
`ZRH-KUBM-01`'de kurulu: `helm version` → v3.20.2

### StorageClass
- `nfs-client` (default) — NFS provisioner: 192.168.74.35:/data/nfs/k8s-pvc

---

## 4. Vault (HashiCorp, K8s içi)

```
Chart:       hashicorp/vault (Helm)
Namespace:   vault
Mode:        HA Raft (3 replica: vault-0/1/2)
UI:          http://<worker-ip>:30820  (NodePort)
Workers:     192.168.74.17 / .18 / .19
In-cluster:  http://vault.vault.svc.cluster.local:8200
```

### Unseal (pod restart sonrası)
```bash
UNSEAL_KEYS=$(ansible-vault view inventory/customers/zurich/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass | grep -A6 vault_unseal_keys)
# 3 farklı key ile her vault pod'una "vault operator unseal" çalıştır
kubectl exec -n vault vault-0 -- vault operator unseal <KEY1>
# ... 3 kez tekrar et her pod için
```

### PKI (Intermediate CA)
```
Root CA:      SmartMessage Internal Root CA
Intermediate: SmartMessage Production Intermediate CA
Mount:        pki_int
AppRole:      ansible-pki (issue certs)
Roles:        data-cluster-svr-cli, data-server-only,
              data-client-only, ingress-tls
```

AppRole credentials vault.yml'de (`vault_pki_approle_role_id`, `vault_pki_approle_secret_id`).

---

## 5. Data Layer Erişim

| Servis | Endpoint | Port | Auth | User | Password Var (vault.yml) |
|--------|----------|------|------|------|--------------------------|
| PostgreSQL (Patroni leader) | 192.168.74.20-22 *(dynamic)* | 5432 | SCRAM-SHA-256 | `postgres` | `vault_postgresql_admin_password` |
| PostgreSQL replication | — | 5432 | SCRAM-SHA-256 | `replicator` | `vault_postgresql_replication_password` |
| MongoDB ReplicaSet | 192.168.74.23-25 | 27017 | SCRAM-SHA-1 | `admin` | `vault_mongodb_admin_password` |
| MongoDB keyfile | — | — | shared keyfile | — | `vault_mongodb_keyfile_content` |
| Redis master | 192.168.74.26 | 6379 | AUTH | — | `vault_redis_password` |
| Redis Sentinel | 192.168.74.26-28 | 26379 | AUTH | — | `vault_redis_password` (shared) |
| RabbitMQ AMQP | 192.168.74.29-31 | 5672 (plain) / 5671 (TLS) | PLAIN | `admin` | `vault_rabbitmq_admin_password` |
| RabbitMQ mgmt | `http://<host>:15672` | 15672 | HTTP Basic | `admin` | `vault_rabbitmq_admin_password` |
| RabbitMQ Erlang cookie | — | — | cluster auth | — | `vault_rabbitmq_erlang_cookie` |
| Etcd | 192.168.74.32-34 | 2379 | none (internal) | — | — |

### Şifreleri Okumak
```bash
ansible-vault view inventory/customers/zurich/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

### Connection String Örnekleri
```bash
# PostgreSQL (via any Patroni node)
PGPASSWORD="$PG_ADMIN" psql -h 192.168.74.20 -U postgres -d postgres

# MongoDB
mongosh "mongodb://admin:$MONGO_ADMIN@192.168.74.23:27017/admin?replicaSet=smp-rs-prod"

# Redis (via Sentinel)
redis-cli -h 192.168.74.26 -p 26379 -a "$REDIS_PASS" SENTINEL get-master-addr-by-name mymaster

# RabbitMQ
rabbitmqadmin -H 192.168.74.29 -u admin -p "$RMQ_ADMIN" list queues
```

### TLS Certificates (Vault PKI'dan)
- Cert'ler `/etc/smartmessage/certs/` dizininde her data sunucuda
- Issuer: `SmartMessage Production Intermediate CA`
- Rotation: 90 gün (TTL)

---

## 6. Nginx API Gateway

```
Hosts:       ZRH-APGW-01 (10.12.9.10), ZRH-APGW-02 (10.12.9.11)
VIP:         10.12.9.50 (keepalived active/passive)
HTTPS:       443
HTTP:        80
Cert:        self-signed *.zurich.local (10 yıl)
             Müşteri CA gelince Vault PKI'dan ingress-tls role ile rotate edilecek
Backend:     K8s NodePort (30443/30080) + internal data layer
```

---

## 7. Kubernetes Namespaces & Workloads

### Namespace Listesi

| Namespace | İçerik | Kurulum |
|-----------|--------|---------|
| `kube-system` | K8s core + **kube-vip** (control plane HA) | kubeadm (static pods) |
| `calico-system` / `tigera-operator` / `calico-apiserver` | Calico CNI | kubeadm + Operator |
| `vault` | HashiCorp Vault HA (Raft) | Helm — hashicorp/vault |
| `observability` | ES + Kibana + Jaeger + Grafana + Prometheus + APM + OTel | Helm — çoklu chart |
| `sre` | SRE toolbox pod (ansible, kubectl, psql, mongosh, redis-cli…) | Helm — sre-chart |
| `cert-manager` | X.509 cert otomasyonu (Let's Encrypt / Vault PKI issuer) | Helm — jetstack/cert-manager |
| `smp-ingress` | HAProxy Ingress Controller | Helm — haproxy-ingress |
| `smp-delivery` | ArgoCD (GitOps — server, controller, repo-server, redis, dex, notifications, applicationset) | Helm — argo/argo-cd |
| `smp-api` | SMP API servisleri | Helm (yarın deploy) |
| `smp-ui` | SMP Web UI | Helm (yarın deploy) |
| `smp-worker` | SMP background worker | Helm (yarın deploy) |

> **Not:** Dev'de naming convention `smp-observability`, `smp-sre`, `smp-secret` şeklinde. Zurich'te ilk kurulumda `observability`, `sre`, `vault` kullanıldı. Rename (Vault Raft data + ES indeks migration gerektirir) sonraki sürüme bırakıldı. Yeni ortamlarda `inventory/customers/<name>/group_vars/all/main.yml` içinde namespace isimleri set edilmeli.

### smp-sre (namespace: sre)
- SRE toolbox pod (ansible, kubectl, psql, mongosh, redis-cli, rabbitmqadmin, vault CLI, helm, k9s, stern, jq, yq, tcpdump, curl…)
- Erişim:
  ```bash
  kubectl -n sre exec -it deployment/sre -- bash
  ```
- PVC: 5Gi NFS backed

### Observability (namespace: observability)
| Bileşen | Durum | Erişim |
|---------|-------|--------|
| Elasticsearch | ✅ Running | `kubectl -n observability port-forward svc/elasticsearch-master 9200` |
| Kibana | ✅ Running | NodePort (Helm default) |
| Jaeger | ✅ Running | all-in-one, UI 16686 |
| Grafana | ✅ Running | NodePort **32080** |
| Prometheus | ✅ Running | kube-prometheus-stack |
| Alertmanager | ✅ Running | - |
| APM Server | ✅ Running | NodePort 31200 |
| OTel Collector | ✅ Running | NodePort gRPC 32417 / HTTP 32418 |
| Heartbeat / Synthetics | ✅ Running | Uptime monitoring |

**Not:** observability-chart template'leri ECK formatında `elasticsearch-es-elastic-user` secret'ını bekliyor, ama resmi `elastic/elasticsearch` Helm chart `elasticsearch-master-credentials` oluşturuyor. Bu manuel olarak oluşturuldu:
```bash
ES_PASS=$(kubectl get secret -n observability elasticsearch-master-credentials -o jsonpath='{.data.password}' | base64 -d)
kubectl create secret generic elasticsearch-es-elastic-user -n observability \
  --from-literal=elastic="$ES_PASS"
```
**TODO:** observability-chart template'leri refactor edilmeli — ya `elasticsearch-master-credentials` kullanacak şekilde, ya da ES deployment ECK operator'e geçirilecek.

### Grafana Login
```
URL:  http://<worker-ip>:32080
User: admin
Pass: kubectl -n observability get secret kube-prometheus-grafana \
        -o jsonpath='{.data.admin-password}' | base64 -d
```

### Elasticsearch Login
```
User: elastic
Pass: kubectl -n observability get secret elasticsearch-master-credentials \
        -o jsonpath='{.data.password}' | base64 -d
```

---

## 8. Versiyonlar

| Component | Version |
|-----------|---------|
| Kubernetes | v1.35.4 |
| PostgreSQL | 18.3 |
| MongoDB | 8.0 |
| RabbitMQ | 4.2.x (Erlang 27.3.x) |
| Redis | 8.6.1 |
| Etcd | 3.5.21 |
| containerd | 2.2.3 |
| Calico | v3.29.3 |
| kube-vip | v0.8.9 |
| Helm | v3.20.2 |
| Vault | v2.0.0 |
| Elasticsearch | 8.5.x (ECK) |
| Kibana | 8.5.x |
| Grafana | 12.x (kube-prometheus-stack) |
| Prometheus | 2.x |
| Nginx | mainline |
| Keepalived | (OS default) |

---

## 9. Ansible Repo

```
GitLab:   gitlab.com/smartmessage/devops-team/sm.ansible
Branch:   zurich (will be merged to main)
```

### Vault password dosyası
```bash
mkdir -p ~/.config/ansible
echo "$ZURICH_VAULT_PASS" > ~/.config/ansible/zurich-vault-pass
chmod 600 ~/.config/ansible/zurich-vault-pass
```

### Edit secrets
```bash
ansible-vault edit inventory/customers/zurich/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

---

## 10. Kurulum Durumu

| # | Faz | Durum | Komponent |
|---|-----|-------|-----------|
| 1 | Sunucu hazırlık | ✅ | Hostname, dnf update, SSH key, /etc/hosts, chrony, SELinux, sysctl |
| 2 | thor user + root rotation | ✅ | SSH key + passwordless sudo, 23 sunucu |
| 3 | K8s cluster | ✅ | 2M + 3W, kube-vip HA, Calico CNI |
| 4 | Helm | ✅ | v3.20.2 ZRH-KUBM-01'de |
| 5 | NFS Server | ✅ | ZRH-NFSS-01 |
| 6 | NFS provisioner (K8s StorageClass) | ✅ | nfs-client default |
| 7 | Vault HA | ✅ | 3 replica, unsealed |
| 8 | Vault PKI | ✅ | Root + Intermediate CA, AppRole, Roles |
| 9 | PostgreSQL 18 Patroni | ✅ | Leader + 2 Replica streaming |
| 10 | MongoDB ReplicaSet | ✅ | 3 node |
| 11 | Redis Sentinel | ✅ | Master + 2 Slave + Sentinel |
| 12 | RabbitMQ Cluster | ✅ | 3 disc node |
| 13 | Etcd Cluster | ✅ | 3 node (Patroni DCS) |
| 14 | Nginx API Gateway | ✅ | 2 node + VIP (keepalived), self-signed cert |
| 15 | smp-sre | ✅ | Helm deploy, 1 pod |
| 16 | smp-observability | ✅ | ES + Kibana + Jaeger + Prometheus + Grafana + APM (18/18 pod) |
| 17 | Data layer re-deploy (güçlü şifrelerle) | ✅ | Default `changeme` → strong random (vault.yml) |
| 18 | cert-manager | ✅ | 3/3 pod (webhook, cainjector, controller) |
| 19 | smp-ingress (HAProxy) | ✅ | NodePort 30080/30443 |
| 20 | smp-delivery (ArgoCD) | ✅ | 8 component (server, controller, repo, redis, dex, notifications, applicationset) |
| 21 | SMP ürün deploy (api/ui/worker) | ⏳ | Yarın sabah |

---

## 11. Customer Action Items — DNS + SSL

Zurich'in **müşteri tarafında** tanımlaması gereken kaynaklar. Kurulum tamamlanınca aşağıdaki bilgiler ayarlanmadan SMP dış dünyaya açılamaz.

### 11.1 Public DNS Kayıtları

Müşteri domain'i için placeholder: `<customer-domain>` (örn. `smp.zurich.ch`).

Tüm kayıtlar APGW VIP'ine yönlendirilir. DMZ VIP public IP'ye NAT edilmiş olmalı.

| Kayıt Türü | Hostname | Hedef | Kullanım |
|-----------|----------|-------|----------|
| **A / CNAME** | `api.<customer-domain>` | APGW VIP (public NAT → 10.12.9.50) | API gateway — SMP REST API |
| **A / CNAME** | `app.<customer-domain>` | APGW VIP | SMP Web UI |
| **A / CNAME** | `cdn.<customer-domain>` | APGW VIP | CDN / SeaweedFS |
| **A / CNAME** | `r.<customer-domain>` | APGW VIP | Click/Open tracking (router) |
| **A / CNAME** | `identity.<customer-domain>` | APGW VIP | Identity server / OIDC |

Alternatif: Wildcard `*.<customer-domain>` → APGW VIP.

### 11.2 SMTP Public DNS (MTA kullanılıyorsa — mevcut deploy'da YOK)
| Kayıt | Değer |
|-------|-------|
| A | `mail.<customer-domain>` → APGW VIP |
| MX | `<customer-domain>` → `mail.<customer-domain>` priority 10 |
| SPF (TXT) | `v=spf1 ip4:<public-ip> -all` |
| DKIM (TXT) | SMP runtime'dan key gelecek |
| DMARC (TXT) | `v=DMARC1; p=quarantine; rua=mailto:dmarc@<customer-domain>` |

### 11.3 SSL Wildcard Certificate (Müşteriden alınacak)

APGW şu an **self-signed** `*.zurich.local` ile çalışıyor (browser uyarısı verir). Müşteri:

1. `*.<customer-domain>` için wildcard TLS cert alsın (Let's Encrypt, DigiCert, GoDaddy vs.)
2. 3 dosyayı versin:
   - `wildcard.<customer-domain>.crt` (PEM)
   - `wildcard.<customer-domain>.key` (PEM)
   - `wildcard.<customer-domain>.ca.crt` (issuing CA chain)

Kurulum (geldikten sonra bizden):
```bash
# certs/ klasörüne koy, inventory/customers/zurich/group_vars/nginx.yml içinde tanımla:
nginx_tls_cert_src: "{{ playbook_dir }}/../certs/wildcard.<customer-domain>.crt"
nginx_tls_key_src:  "{{ playbook_dir }}/../certs/wildcard.<customer-domain>.key"

# Re-run gateway:
ansible-playbook -i inventory/customers/zurich/hosts.yml playbooks/gateway.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass --tags tls
```

### 11.4 Network / Firewall

Müşteri güvenlik duvarında açılması gereken:

| Yön | Port | Protokol | Kaynak | Hedef | Neden |
|-----|------|----------|--------|-------|-------|
| **Inbound** | 443 | TCP (HTTPS) | 0.0.0.0/0 | APGW VIP | Web/API/CDN erişimi |
| **Inbound** | 80 | TCP (HTTP) | 0.0.0.0/0 | APGW VIP | HTTP→HTTPS redirect |
| **Outbound** | 443 | TCP | Tüm sunucular | Internet | Registry, Helm, Let's Encrypt |
| **Outbound** | 53 | UDP | Tüm sunucular | 8.8.8.8 | DNS |

### 11.5 Internal DNS (opsiyonel)

Zurich internal DNS'inde (DC varsa) internal hostname'ler resolve edilebilir:

| Internal Hostname | IP | Kullanım |
|-------------------|-----|----------|
| `api-internal.zurich.local` | 10.12.9.50 | VIP internal erişim |
| `k8s.zurich.local` | 192.168.74.50 | K8s API (kube-vip) |
| `vault.zurich.local` | `<kw01/02/03>:30820` | Vault UI |
| `grafana.zurich.local` | `<kw*>:32080` | Grafana |

Şu an DNS yerine `/etc/hosts` kullanılıyor (tüm sunucularda SMP cluster isimleri). DC'ye bu kayıtlar eklenirse dışarıdan isimsel erişim mümkün olur.

---

## 12. Post-Install Tasks

### Security
- [ ] Root password rotation per-server (şu an tek shared password)
- [ ] Vault initial root token **revoke** + namespace-based token'lar oluştur
- [ ] Root SSH login disable (`PermitRootLogin no`) — thor user yeterli
- [ ] Müşteri wildcard CA → Vault PKI'ya import, APGW cert rotate

### Credential Rotation
- [ ] PostgreSQL admin + replication password
- [ ] MongoDB keyfile + admin password
- [ ] Redis auth password
- [ ] RabbitMQ admin password
- [ ] ES/Kibana/Grafana admin password

### Backup
- [ ] Vault unseal keys → 1Password (`sm.ansible/zurich-unseal-keys`)
- [ ] Etcd snapshot cron (daily)
- [ ] PostgreSQL `pg_basebackup` (daily + WAL archive)
- [ ] MongoDB `mongodump` (daily)
- [ ] NFS rsync → offsite (daily)

### Monitoring / Alert
- [ ] Disk usage alert (>85%)
- [ ] Memory alert (>90%)
- [ ] Patroni leader change alert
- [ ] RabbitMQ cluster partition alert
- [ ] Elasticsearch cluster yellow/red alert
- [ ] Certificate expiry alert (30 gün önce)
