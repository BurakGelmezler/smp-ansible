# ZRH Access v1.0

**Customer:** Zurich
**Environment:** PROD (Canlı Doğrulandı)
**Last Updated:** 2026-04-17
**DC:** Bulutistan (Y) — hostname standardı `ZRH-Y-<ROL>-NN`

---

## 0. 🔐 Master Credentials (KAYIT ALTINA AL!)

> Bu değerler 2026-04-17 tarihinde bizzat benim tarafımdan set edildi. Başka yerde yedeği YOKTUR — bu dosyadan sil, 1Password/KeePass/secure vault'a kaydet ve işi bitince bu bölümü çıkar.

### Root SSH + thor Passwords — UNIQUE per-VM (2026-04-17)
Her makinada **farklı** root ve thor password'u var. thor hem SSH key hem password ile girebilir (break-glass).

| Hostname | IP | root | thor |
|----------|-----|------|------|
| ZRH-Y-APGW-01 | 10.12.9.10 | `t6Viw16YZJWCc4y0wP` | `PxxeYUyIyRvh0CI70p` |
| ZRH-Y-APGW-02 | 10.12.9.11 | `4VRHyoCK5VfA0qNJjb` | `mJziltUlVBNBvm4qBc` |
| ZRH-Y-KUBM-01 | 192.168.74.40 | `E1JlGnxZVHERHSBV4p` | `gbTbxTX5A8cX3Z2Z9Y` |
| ZRH-Y-KUBM-02 | 192.168.74.16 | `OVAzvf8N9L1esVzOMd` | `IFzo4jbwHMTchobxDZ` |
| ZRH-Y-KUBW-01 | 192.168.74.17 | `lv80WzOEZpfJdCbOz0` | `5zGZ5L6OwSej2tvj7m` |
| ZRH-Y-KUBW-02 | 192.168.74.18 | `i60iffAAX4t58UXCgH` | `Dt0TKHrZl1biq4SuLv` |

> **Not:** Tüm 24 VM için tablo aşağıda §2.1'de. vault ile `customers/zurich/host_vars/<hostname>.yml` altında encrypted olarak da saklanıyor.

- Rotation tarihi: 2026-04-17 13:20 Istanbul
- Root SSH key ile de erişim var: `ssh -i ~/.ssh/zurich_rsa root@<ip>`
- thor SSH key: `ssh -i ~/.ssh/zurich_thor thor@<ip>` (passwordless + NOPASSWD sudo)
- Password'ler konsol/break-glass amaçlı

### Ansible-Vault Password
```
Password: mGJsZdccfP3A3JBC
File:     ~/.config/ansible/zurich-vault-pass (local Mac'te, chmod 600)
```
- `customers/zurich/group_vars/all/vault.yml` bu şifreyle açılır
- Yedek: 1Password → `sm.ansible/zurich-vault-password` entry'sine kaydet
- Ansible komutlarına ekle: `--vault-password-file=~/.config/ansible/zurich-vault-pass`

### AD Domain Leave (devops@zurich.local)
```
Password: Master.23
```
- `realm leave --user=devops zurich.local` komutu için
- Müşteri verdi; DC kaldırıldıktan sonra Linux'lar AD'den ayrılacak

### Rancher Bootstrap (cattle-system UI ilk login)
```
URL:       http://192.168.74.17:31843
User:      admin
Password:  3/q+Io19ETgiu6Ug5+kIFZDQjX97okhq
```
- İlk UI login'inde UI'dan değiştir, yeni şifreyi `vault_rancher_password` olarak vault'a kaydet

### SeaweedFS S3 Keys (ZRH-Y-SWFS-01 @ 192.168.74.37:8333)
```
swfs_admin: tjyQ2Z48jDWgKVfzYNj3mJPmjpDRod
swfs_app:   FmmY15vdU8iJAwGlZizqkfpYlSEvCp
```

### RKE2 Cluster Token (shared secret for node registration)
```
Token: 5f1da65a9cfabf52f716eb262076870fcb9a46f7e59523c2
```
- Tüm server+agent node'lar `/etc/rancher/rke2/config.yaml` içinde bu token'ı kullanır
- vault.yml: `vault_rke2_token`
- Yeni node eklerken de aynı token
- Dev cluster distribution: **RKE2**, Zurich de aynı standarda geçiyor (kubeadm → RKE2 migration)

### Data Layer Passwords (2026-04-17 rotate edildi)
| Servis | User | Password |
|--------|------|----------|
| PostgreSQL (admin) | `postgres` | `xuW6H9HfEC7aLjSZSNr0DW5U` |
| PostgreSQL (replication) | `replicator` | `FZ1LLZfQ4fTVvJ1CBfs7yyQl` |
| MongoDB (admin) | `admin` | `20qmQLGlzzedIEWD5Rrm3LVN` |
| Redis (shared — master+slave+sentinel) | — | `Z5KIWiynIp0dXNYaDBjRGw62` |
| RabbitMQ (admin — guest silindi) | `admin` | `rhzpiRpAgXfvX1sL7HwExhDE` |
| RabbitMQ Erlang Cookie | — | `NIUVCHTDRNDWDQTSIPMO` |

### Vault Unseal Keys + Root Token (2026-04-17 RE-INIT)
Önceki keys'ler kayıpti → vault sts ve PVC'ler silindi, temiz re-init yapıldı:

```
Root Token:  hvs.jX09hOecuoGIU6ykn9uwMhbe

Unseal Keys (3 of 5 gerekli):
  1) nh9OYGNXj0PU6+cSlezJp2fGCiya4iwNbONepwknFAz3
  2) tkClNUdIeXoaPcPPAz+oxWuzQ9vt4TY3f89MoIpGg7N2
  3) xPRn8qAN1mHDZI7ydOw2tEYfpbXfFeVwfT7av5+qjOzD
  4) SCITWj3EA5aikWDvJGP7IaLiBQ80iFtcNmZKpVtm0XVU
  5) 28K6yyz1U64tzV1Pj1YVzEUmOF2Ta4TshNHsQQjls9+4
```

vault.yml içinde `vault_root_token` + `vault_unseal_keys` olarak encrypted saklanıyor.

**Unseal komutu (pod restart sonrası):**
```bash
kubectl exec -n smp-secret vault-0 -- vault operator unseal <key1>
kubectl exec -n smp-secret vault-0 -- vault operator unseal <key2>
kubectl exec -n smp-secret vault-0 -- vault operator unseal <key3>
# vault-1 ve vault-2 için de tekrar et
```

**TODO (yeni vault'ta):**
- [ ] PKI engine kur (Root CA + Intermediate CA)
- [ ] AppRole auth backend
- [ ] Data layer cert'leri rotate et (yeni CA ile)
- [ ] vault.yml → `vault_pki_approle_role_id`, `vault_pki_approle_secret_id` güncelle

---

> 🔐 Tüm credentials `customers/zurich/group_vars/all/vault.yml` içinde ansible-vault ile şifreli. Vault password yukarıdaki §0 → Ansible-Vault Password bölümünde. Eski (kayıp password'lu) vault `.lost-2026-04-17.bak` olarak arşivlendi.

---

## 1. VPN

Zurich infra'ya erişim için **SSL VPN** bağlantısı zorunlu.

---

## 2. SSH Admin

### thor (günlük ops — 24/24 VM'de kurulu, doğrulandı 2026-04-17)
```bash
ssh -i ~/.ssh/zurich_thor thor@<ip>
# Passwordless sudo otomatik (NOPASSWD ALL via /etc/sudoers.d/thor)
```

Özellikler:
- `useradd -m -s /bin/bash thor` — home dir ile
- `~/.ssh/authorized_keys` = `~/.ssh/zurich_thor.pub`
- `/etc/sudoers.d/thor` = `thor ALL=(ALL) NOPASSWD:ALL` (mod 0440)

### root (break-glass, key + password)
```bash
# SSH key (önerilir):
ssh -i ~/.ssh/zurich_rsa root@<ip>

# Password (konsol / acil durum):
# Her VM için farklı → §2.1 tablosu / vault.yml host_vars
```

---

## 2.1 Per-VM Credentials (TÜM 24 VM — 2026-04-17)

Her VM için **unique** root ve thor password. Encrypted saklama: `customers/zurich/host_vars/<hostname>.yml` (`vault_host_root_password`, `vault_host_thor_password`).

| Hostname | IP | root | thor |
|----------|-----|------|------|
| ZRH-Y-APGW-01 | 10.12.9.10 | `t6Viw16YZJWCc4y0wP` | `PxxeYUyIyRvh0CI70p` |
| ZRH-Y-APGW-02 | 10.12.9.11 | `4VRHyoCK5VfA0qNJjb` | `mJziltUlVBNBvm4qBc` |
| ZRH-Y-KUBM-01 | 192.168.74.40 | `E1JlGnxZVHERHSBV4p` | `gbTbxTX5A8cX3Z2Z9Y` |
| ZRH-Y-KUBM-02 | 192.168.74.16 | `OVAzvf8N9L1esVzOMd` | `IFzo4jbwHMTchobxDZ` |
| ZRH-Y-KUBW-01 | 192.168.74.17 | `lv80WzOEZpfJdCbOz0` | `5zGZ5L6OwSej2tvj7m` |
| ZRH-Y-KUBW-02 | 192.168.74.18 | `i60iffAAX4t58UXCgH` | `Dt0TKHrZl1biq4SuLv` |
| ZRH-Y-KUBW-03 | 192.168.74.19 | `eZSS8PNfTt2YeAJkNK` | `VCkElBTxn48e0QKhhi` |
| ZRH-Y-PSQL-01 | 192.168.74.20 | `f8WLlBuaHJVCweNSmT` | `2Oq9FsxPLnv0idMfws` |
| ZRH-Y-PSQL-02 | 192.168.74.21 | `t3f7sw4OadKcoAS0Ee` | `M0bpI7A01KJrgrRGLZ` |
| ZRH-Y-PSQL-03 | 192.168.74.22 | `1WwtYZJnQ8eVxLEEJk` | `LU2vphV6JYYTta0v9t` |
| ZRH-Y-MONG-01 | 192.168.74.23 | `awLm7pX38djV27t1YU` | `FAfsbDIaxV94mbmSi1` |
| ZRH-Y-MONG-02 | 192.168.74.24 | `dhqNMhEbi1RLwUxJ7W` | `YN5NObbvhdMaNuedRO` |
| ZRH-Y-MONG-03 | 192.168.74.25 | `ODLSZ8B0HOuStgu4D4` | `z8zuQgCAim2wBYPHnO` |
| ZRH-Y-RDIS-01 | 192.168.74.26 | `AabcYR49sG7zGvDxtG` | `BfpEdaqSdezCAZ5yOE` |
| ZRH-Y-RDIS-02 | 192.168.74.27 | `Gqf8ACTfEkLQbSAOMe` | `6eCV2xuIw4kfXWRhPR` |
| ZRH-Y-RDIS-03 | 192.168.74.28 | `1sId9HmPNzBEdhxyTa` | `Zx4DsO5Lln7I6gUBol` |
| ZRH-Y-RBMQ-01 | 192.168.74.29 | `vr85jQuZh1cC3bnYCp` | `9Wav2kxEvncM3h5dQ1` |
| ZRH-Y-RBMQ-02 | 192.168.74.30 | `P8YlZ9HiKT4qRc9xaH` | `a0sSsraAlbEcM3vhH5` |
| ZRH-Y-RBMQ-03 | 192.168.74.31 | `XltdgZeAfbNDTiKw9f` | `lLrBj66nb48VLVfdvs` |
| ZRH-Y-ETCD-01 | 192.168.74.32 | `GWlhhXYvMkGywgjYyN` | `7L6VDzlRAobOSBGbwf` |
| ZRH-Y-ETCD-02 | 192.168.74.33 | `R03H2DELjXvQtGYESD` | `XLcvUK723CleVUcSe0` |
| ZRH-Y-ETCD-03 | 192.168.74.34 | `Uw2t1DO0BK2eCDK83u` | `PGBreE6niwoZ2rBO8T` |
| ZRH-Y-NFSS-01 | 192.168.74.35 | `Mx4QbQBi6dhq3KoZ75` | `Bz5CYrnvTY42npWgph` |
| ZRH-Y-SWFS-01 | 192.168.74.37 | `JnjNZ24rih5jYPs3Ay` | `4pQ42epKT7PVrVoXKC` |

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
- `nfs-csi` (default) — CSI driver (`nfs.csi.k8s.io`, chart: `csi-driver-nfs` v4.11.0)
  - Server: 192.168.74.35, path: /data/nfs/k8s-pvc
  - Dev/UAT/PROD standart → hepsi aynı StorageClass adı
  - Legacy `nfs-subdir-external-provisioner` (nfs-client) kaldırıldı (2026-04-17)

---

## 4. Vault (HashiCorp, K8s içi)

```
Chart:       hashicorp/vault (Helm)
Namespace:   smp-secret
Mode:        HA Raft (3 replica: vault-0/1/2)
UI:          http://<worker-ip>:30820  (NodePort)
Workers:     192.168.74.17 / .18 / .19
In-cluster:  http://vault.vault.svc.cluster.local:8200
```

### Unseal (pod restart sonrası)
```bash
UNSEAL_KEYS=$(ansible-vault view customers/zurich/group_vars/all/vault.yml \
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
| SeaweedFS Master | 192.168.74.37 | 9333 | none | — | — |
| SeaweedFS Filer | 192.168.74.37 | 8888 | none | — | — |
| SeaweedFS S3 | 192.168.74.37 | 8333 | AWS SigV4 | `swfs_admin` / `swfs_app` | `vault_seaweedfs_admin_secret` / `vault_seaweedfs_app_secret` |

### Şifreleri Okumak
```bash
ansible-vault view customers/zurich/group_vars/all/vault.yml \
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

## 5.1 SeaweedFS (S3-Compatible Object Storage)

Zurich'te eski `ZRH-ELK-01` sunucusu yeniden tanımlandı → **`ZRH-Y-SWFS-01` (192.168.74.37)** SeaweedFS all-in-one node.

```
Role:         master + volume + filer + s3  (single-node)
Version:      4.17
Data dir:     /data/seaweedfs
Ports:
  Master UI: 9333
  Volume:    8080
  Filer:     8888
  S3 API:    8333
Replication:  "000" (single node, çoğaltma yok)
TLS:          vault_seaweedfs_* secret'ları ile
```

### S3 Credentials
vault.yml içinden:
```yaml
vault_seaweedfs_admin_secret: "<access-key>"  # user swfs_admin
vault_seaweedfs_app_secret:   "<access-key>"  # user swfs_app
```

### Deploy
```bash
ansible-playbook -i customers/zurich/data.yml \
  playbooks/seaweedfs.yml --limit seaweedfs \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

### Test
```bash
# Master durumu
curl -s http://192.168.74.37:9333/cluster/status | jq

# S3 API (aws-cli ile)
aws --endpoint-url http://192.168.74.37:8333 \
    --profile zrh-swfs s3 ls
```

### SMP Entegrasyonu
Platform UI/API `CDN` / medya asset'lerini bu S3 bucket'a yazacak. Config key:
```
Smp__Storage__Type           = "S3"
Smp__Storage__S3__Endpoint   = "http://192.168.74.37:8333"
Smp__Storage__S3__AccessKey  = swfs_app
Smp__Storage__S3__SecretKey  = <vault_seaweedfs_app_secret>
Smp__Storage__S3__Bucket     = smp-media
```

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
| `smp-secret` | HashiCorp Vault HA (Raft) | Helm — hashicorp/vault |
| `smp-observability` | ES + Kibana + Jaeger + Grafana + Prometheus + APM + OTel | Helm — çoklu chart |
| `smp-sre` | SRE toolbox pod (ansible, kubectl, psql, mongosh, redis-cli…) | Helm — sre-chart |
| `cert-manager` | X.509 cert otomasyonu (Let's Encrypt / Vault PKI issuer) | Helm — jetstack/cert-manager |
| `smp-ingress` | HAProxy Ingress Controller | Helm — haproxy-ingress |
| `smp-delivery` | ArgoCD (GitOps — server, controller, repo-server, redis, dex, notifications, applicationset) | Helm — argo/argo-cd |
| `smp-api` | SMP API servisleri | Helm (yarın deploy) |
| `smp-ui` | SMP Web UI | Helm (yarın deploy) |
| `smp-worker` | SMP background worker | Helm (yarın deploy) |
| `cattle-system` | **Rancher** cluster management UI | Helm — `smp-helm/rancher-chart` (umbrella) |

> **Not:** Namespace isimlendirme dev konvansiyonuna (`smp-*`) uyumlu hale getirildi (2026-04-17). Vault yeniden kuruldu — unseal keys, root token ve AppRole credentials vault.yml'de güncel.

### smp-sre (namespace: smp-sre)
- SRE toolbox pod (ansible, kubectl, psql, mongosh, redis-cli, rabbitmqadmin, vault CLI, helm, k9s, stern, jq, yq, tcpdump, curl…)
- Erişim:
  ```bash
  kubectl -n smp-sre exec -it deployment/sre -- bash
  ```
- PVC: 5Gi NFS backed

### Observability (namespace: smp-observability)
| Bileşen | Durum | Erişim |
|---------|-------|--------|
| Elasticsearch | ✅ Running | `kubectl -n smp-observability port-forward svc/elasticsearch-master 9200` |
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
ES_PASS=$(kubectl get secret -n smp-observability elasticsearch-master-credentials -o jsonpath='{.data.password}' | base64 -d)
kubectl create secret generic elasticsearch-es-elastic-user -n smp-observability \
  --from-literal=elastic="$ES_PASS"
```
**TODO:** observability-chart template'leri refactor edilmeli — ya `elasticsearch-master-credentials` kullanacak şekilde, ya da ES deployment ECK operator'e geçirilecek.

### Rancher (namespace: cattle-system) ✅
```
Chart:        smp-helm/rancher-chart (umbrella over rancher-stable/rancher 2.13.3)
Hostname:     rancher.zurich.local
Replicas:     3 (rancher-5b66f8c8d4-*)
Access:       http://192.168.74.17:31843  → HTTPS redirect (:31443)
Bootstrap:    admin / 3/q+Io19ETgiu6Ug5+kIFZDQjX97okhq
              (vault_rancher_bootstrap_password → vault.yml'ye eklenecek;
               ilk UI login'inde mutlaka değiştir, sonra vault'a kaydet)
```

**Yeniden kurulum / upgrade:**
```bash
helm upgrade --install rancher /tmp/rancher-chart \
  -n cattle-system --create-namespace \
  -f /tmp/rancher-chart/values-prod.yaml \
  --set rancher.hostname=rancher.zurich.local \
  --set rancher.bootstrapPassword="$(ansible-vault view ... | grep bootstrap)" \
  --set cert-manager.enabled=false   # cert-manager zaten kurulu
```

**Ansible ile alternatif:**
```yaml
# group_vars/all/main.yml
kube_rancher_enabled: true
kube_rancher_hostname: "rancher.zurich.local"

# vault.yml
kube_rancher_bootstrap_password: "<strong-pass>"
```
`ansible-playbook -i customers/zurich/k8s.yml playbooks/kubernetes.yml --tags rancher`

### Grafana Login
```
URL:  http://<worker-ip>:32080
User: admin
Pass: kubectl -n smp-observability get secret kube-prometheus-grafana \
        -o jsonpath='{.data.admin-password}' | base64 -d
```

### Elasticsearch Login
```
User: elastic
Pass: kubectl -n smp-observability get secret elasticsearch-master-credentials \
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
ansible-vault edit customers/zurich/group_vars/all/vault.yml \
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
| 21 | Rancher (cattle-system) | ✅ | `smp-helm/rancher-chart` 2.13.3 — 3 replica + webhook, NodePort 31843 |
| 22 | Hostname rename (ZRH-Y-XXXX) | ⏳ | `playbooks/hostname-rename.yml` — inventory güncel, OS uygulanacak |
| 23 | Domain leave (zurich.local'den çıkış) | ⏳ | `playbooks/domain-leave.yml` — DC kaldırıldı, Linux'lar AD'den çıkar |
| 24 | ZRH-Y-SWFS-01 (SeaweedFS) | ⏳ | Eski ELK-01 → SeaweedFS single-node, `playbooks/seaweedfs.yml` |
| 25 | SMP ürün deploy (api/ui/worker) | ✅ | Detay §13 |
| 26 | Vault re-init (new Root+Intermediate CA) | ✅ | root token `hvs.Sx8xPGIzjBbDIs7cKaT4XUXF`, AppRole role_id `e562e5e0-5f0c-bd5f-0a1e-b8db860b3063` (vault.yml'de) |
| 27 | Data layer cert rotate (new CA, localhost removed from SAN) | ✅ | 15 node yeni cert, tüm servisler restart (PG/Mongo/Redis/RMQ) |
| 28 | smp-ingress HAProxy (PG Patroni + RMQ routing) | ✅ | `haproxy.smp-ingress.svc.cluster.local:5002/5003/5671/5672` |

---

## 13. SMP Product Deploy (final state)

**Deployed:** `smp-api` + `smp-worker` + `smp-ui` namespaces (helm install from `smp-helm` main)

| Chart | Namespace | Values | Pod Sayısı | Not |
|-------|-----------|--------|-----------|-----|
| smp-api-chart | smp-api | `values-postgre-prod.yaml` + `values-postgre-zurich.yaml` | 12 | 11 Running, 1 ImagePullBackOff (smp-conversation-api image `sm.conversation-repo:dev-8e31d439` yok/yetkisiz) |
| smp-worker-chart | smp-worker | same | 16 | 13 Running, 2 ImagePullBackOff (conversation-wrk, journeybuilder-wrk), 1 CreateContainerConfigError (common-wrk) |
| smp-ui-chart | smp-ui | same | 2 | **2/2 Ready** (router-ui, ui) |

**Zurich-specific config (commit `smp-helm/e4549e6`):**
- `smp-api-chart/values-postgre-zurich.yaml`
- `smp-worker-chart/values-postgre-zurich.yaml`
- `smp-ui-chart/values-postgre-zurich.yaml`

Key overrides:
- `vaultTokenBase64`: Zurich root token (base64)
- `redisConfigIp`: 192.168.74.26:26379 (Sentinel)
- `mongoConfigIP` + replica: 192.168.74.23-25
- `sqlDbName.*`: `smp_zurich_prod_*` (7 DB)
- `rabbitmqConfigIP.virtualHost`: `smp_zurich_prod`
- `MetricsAllowedSubnets`: includes 192.168.74.0/24

**Bootstrap artefaktları (bu deploy'da elle oluşturuldu, sonraki müşteri deploy'larında Ansible role'ü yazılmalı):**
- PG user `odc` + 7 DB (`smp_zurich_prod_{campaign,common,content,identity,journey,otp,conversation}`) on `zrh-y-psql-02` (Patroni leader)
- RMQ user `smartmessage` + vhost `smp_zurich_prod` on `zrh-y-rbmq-01`
- K8s secret `vault-token-secret` (key `token`) in smp-api/worker/ui
- K8s secret `gitlab-imagepull` (docker-registry) in smp-api/worker/ui
- Passwords in `customers/zurich/group_vars/all/vault.yml`: `vault_smp_pg_odc_password`, `vault_smp_rmq_smartmessage_password`

**Known gaps (post-deploy):**
1. Çoğu API/Worker pod CrashLoopBackOff — uygulama Vault'tan secret çekmeye çalışıyor ama `smp/data/*` path'leri populate edilmedi. Migration scriptleri de koşmadı (tablolar yok).
2. `conversation` servis image'ı registry'de yok — GitLab CI pipeline'ı ya çalıştırılmamış ya da repo path farklı. Doğru tag kontrol edilmeli.
3. `identityConfig.authority` iç servis URL'ine yönlendirilmiş (`http://smp-identityserver-api.smp-api.svc.cluster.local:5016`). Public DNS hazır olunca müşteri domain'iyle (`identity.<customer-domain>`) güncellenecek.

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
# certs/ klasörüne koy, customers/zurich/group_vars/nginx.yml içinde tanımla:
nginx_tls_cert_src: "{{ playbook_dir }}/../certs/wildcard.<customer-domain>.crt"
nginx_tls_key_src:  "{{ playbook_dir }}/../certs/wildcard.<customer-domain>.key"

# Re-run gateway:
ansible-playbook -i customers/zurich/apigateway.yml playbooks/apigateway.yml \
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

## 12. Domain Leave (AD'den çıkış)

DC kaldırıldığı için Linux VM'leri `zurich.local` domain'inden çıkıyor.

**Manuel akış (tek makine için):**
```bash
ssh -i ~/.ssh/zurich_thor thor@<host>
sudo realm leave --user=devops zurich.local
# Password: Master.23

# DNS & search domain temizle
NIC=$(nmcli -t -f NAME c show --active | head -1)
sudo nmcli con mod "$NIC" ipv4.dns "8.8.8.8 8.8.4.4"
sudo nmcli con mod "$NIC" ipv4.dns-search ""
sudo nmcli con mod "$NIC" ipv4.ignore-auto-dns yes
sudo nmcli con up "$NIC"

# Doğrula
realm list          # boş olmalı
getent hosts www.google.com
curl -s -o /dev/null -w "%{http_code}\n" https://www.google.com
```

**Playbook ile toplu (önerilir):**
```bash
# Önce vault.yml'ye vault_ad_leave_password: "Master.23" ekle
ansible-playbook -i customers/zurich/data.yml \
                -i customers/zurich/k8s.yml \
  playbooks/domain-leave.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```

Playbook adımları (`playbooks/domain-leave.yml`):
1. `realm list` ile kontrol (idempotent)
2. `realm leave --user=devops zurich.local` (expect ile parola)
3. SSSD stop + `/var/lib/sss/db`, `/var/lib/sss/mc`, `/etc/sssd/sssd.conf` temizlik
4. `/etc/krb5.conf.d/zurich.local` kaldır
5. NetworkManager: DNS=8.8.8.8 & 8.8.4.4, dns-search='', ignore-auto-dns=yes
6. `/etc/resolv.conf` fallback yaz
7. Hostname short form'a çek
8. Doğrula: realm list boş, getent, HTTPS reachability

**Pilot test sırası:** `zrh-y-nfss-01` → sonuç iyi ise kalan 22 makine (`serial: 5`).

---

## 13. Hostname Rename (ZRH → ZRH-Y)

Makina ismine `-Y-` (Bulutistan DC) eklemek için:
```bash
ansible-playbook -i customers/zurich/data.yml \
                -i customers/zurich/k8s.yml \
  playbooks/hostname-rename.yml \
  --vault-password-file=~/.config/ansible/zurich-vault-pass
```
Playbook `hostnamectl set-hostname` + `/etc/hostname` + `/etc/hosts` mapping'i günceller.

> ⚠️ **K8s node rename**: Sadece OS hostname değişirse kubelet eski isimle register kalır. Bu playbook K8s master/worker'larda **OS hostname** değiştirir, ama `kubectl get nodes` sonucu manuel drain/delete/rejoin ile uyumlu hale getirilmelidir. Bunu **ayrı bir sürdürme penceresinde** yap.

---

## 14. Post-Install Tasks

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
