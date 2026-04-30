# Sıfırdan Kurulum — Install Order

**Audience:** smp-ansible operator (yeni env veya yeni müşteri kurulumu).
**Scope:** Ansible-only (+ Helm/ArgoCD K8s sonrasında).

> **Önkoşul:** VM'ler provisioned (vCenter/ESXi tarafı tamam — bkz. `customers/<env>/docs/<ENV>-VM-INVENTORY-v*.md`). Tüm VM'lerde fresh Rocky Linux 9.x + temporary root password (örn: `Odc123456!`). Hostname'ler vCenter'da set edilmiş.

---

## Kurulum tier'ları

```
[Tier 0]  VM hardening (operator → all VMs)
   │
   ▼
[Tier 1]  K8s cluster (operator → 6 K8s VMs)
   │
   ▼
[Tier 2]  smp-sre + Vault HA + Vault bootstrap (helm install + ansible from smp-sre pod)
   │
   ▼
[Tier 3]  Data layer (ansible from smp-sre pod → 21 data VMs)
   │
   ▼
[Tier 4]  API Gateway + SMP application Helm charts
```

Sıra **kritik**: PKI cert provisioning Vault'a bağlı (Tier 2), Vault K8s'e bağlı (Tier 1). Data layer cert'leri Vault'tan gelir → Vault önce gelmeli.

---

## Tier 0 — VM Hardening (Operator Mac → all VMs)

| # | Playbook | Hedef | Süre |
|---|----------|-------|------|
| 0.1 | `playbooks/preflight.yml` | tüm VM'ler | <1 dk |
| 0.2 | `playbooks/vm-bootstrap.yml` | tüm VM'ler | 2-3 dk |

**0.2 vm-bootstrap detay:**
- `thor` user create + NOPASSWD sudo
- thor SSH public key authorized_keys'e push (`vm_bootstrap_thor_pub_key` group var)
- Per-VM unique root + thor password (`host_vars/<host>.yml::vault_host_root_password / _thor_password`)
- SSH harden: `PermitRootLogin no`, `PasswordAuthentication yes` (thor break-glass)

```bash
# İlk çalıştırma — ROOT password ile
ansible-playbook -i customers/<env>/data.yml \
  -i customers/<env>/k8s.yml \
  -i customers/<env>/apigateway.yml \
  playbooks/vm-bootstrap.yml \
  -e ansible_user=root -e 'ansible_password=Odc123456!' \
  --vault-password-file ~/.config/ansible/<env>-vault-pass \
  --forks=15

# Sonraki çalıştırmalar — thor + key (root SSH artık kapalı)
ansible-playbook -i customers/<env>/data.yml \
  playbooks/vm-bootstrap.yml \
  --vault-password-file ~/.config/ansible/<env>-vault-pass
```

**Önkoşul:**
- `~/.ssh/<env>-thor` (private key, ed25519) operator Mac'te
- `customers/<env>/host_vars/<host>.yml` her VM için ansible-vault ile encrypted
- `~/.config/ansible/<env>-vault-pass` operator Mac'te

**Pre-existing user temizliği (eğer template VM'lerde varsa):**
```bash
# odcinfra örnek — sudoers + user + home dir
ansible all -i ... -b \
  -m ansible.builtin.lineinfile \
  -a 'path=/etc/sudoers regexp="^odcinfra" state=absent validate="/usr/sbin/visudo -cf %s"'
ansible all -i ... -b -m ansible.builtin.user -a 'name=odcinfra state=absent remove=yes force=yes'
```

**OS update + reboot (best practice):**
```bash
ansible all -i ... -b -m ansible.builtin.dnf -a 'name=* state=latest'
ansible all -i ... -b -m ansible.builtin.reboot -a 'reboot_timeout=300'
```

---

## Tier 1 — K8s Cluster (Operator Mac → 6 K8s VMs)

| # | Playbook | Hedef | Süre |
|---|----------|-------|------|
| 1.1 | `playbooks/kubernetes.yml` | kube_master + kube_worker | 10-15 dk |

**Phase 1 (common):** OS prep — DNS, timezone, SELinux permissive, base packages (chrony/jq/lvm2/...), sysctl, ulimits, THP off, firewalld.
**Phase 2 (cert opt-in):** Vault PKI cert provisioning. **K8s'te Vault yoksa otomatik skip edilir** (`cert_provider != "vault"` veya `vault_pki_addr is undefined`).
**Phase 3 (RKE2):** Master-first bootstrap → kube-vip static pod (HA) → diğer master'lar join → worker'lar join → CNI (Cilium) → ingress (rke2-ingress-nginx hostNetwork) → Hubble → Longhorn.

```bash
ansible-playbook -i customers/<env>/k8s.yml \
  playbooks/kubernetes.yml \
  --vault-password-file ~/.config/ansible/<env>-vault-pass
```

**Kritik vars (`group_vars/all/main.yml` veya `customers/<env>/k8s.yml`):**
```yaml
rke2_token: "{{ vault_rke2_token }}"          # 64-hex random, vault.yml'da
rke2_vip_address: "10.x.y.z"                  # kube-vip ARP claim
rke2_vip_interface: "ens33"
rke2_vip_enabled: true
rke2_longhorn_enabled: true
rke2_longhorn_replica_count: 3
rke2_longhorn_set_default_sc: true
rke2_cni: "cilium"
gitlab_deploy_token: "{{ vault_gitlab_deploy_token }}"   # platform-artifacts pull
```

**Tier 1 sonrası doğrulama:**
```bash
ssh thor@<master-ip> "sudo /var/lib/rancher/rke2/bin/kubectl --kubeconfig=/etc/rancher/rke2/rke2.yaml get nodes"
# Beklenti: 3 master + 3 worker, hepsi Ready.
```

---

## Tier 2 — smp-sre + Vault + Vault bootstrap

Bu tier'dan itibaren ansible **smp-sre pod**'undan koşar (cluster'a yakın, kubectl/helm/ansible/hubble/grpcurl pre-installed).

| # | Tool | Hedef | Süre |
|---|------|-------|------|
| 2.1 | `helm install` | smp-sre namespace (workstation pod) | 1 dk |
| 2.2 | `helm install` | smp-secret namespace (Vault HA Raft 3-pod) | 2 dk |
| 2.3 | `playbooks/vault-bootstrap.yml` (smp-sre pod'dan) | Vault init/unseal/PKI/AppRole | 2-3 dk |

```bash
# 2.1 — smp-sre (operator Mac veya bootstrap)
helm install smp-sre smp-helm/smp-sre -n smp-sre --create-namespace

# 2.2 — Vault (operator Mac, henüz smp-sre pod yok için ansible çalıştıramıyoruz)
helm install vault smp-helm/smp-secret -n smp-secret --create-namespace -f customers/<env>/values/vault.yaml

# 2.3 — Vault bootstrap (smp-sre pod'a exec)
kubectl -n smp-sre exec -it deploy/sre -- bash
$ ansible-playbook -i customers/<env>/k8s.yml \
    playbooks/vault-bootstrap.yml \
    --vault-password-file /vault-pass/<env>-vault-pass \
    --tags pki,approle
```

**vault-bootstrap çıktıları:**
- 5/3 Shamir unseal keys (yeni env için saklanmalı, vault.yml'a değil — ayrı doc)
- Root token (vault.yml encrypt'e konur)
- PKI Root CA + Intermediate CA + 5 role (postgresql, mongodb, redis, rabbitmq, ingress-tls...)
- AppRole (ansible-pki) — role_id + secret_id vault.yml'a

**Tier 2 sonrası kritik:**
- `vault_pki_addr: http://<k8s-vip>:30820` artık `customers/<env>/group_vars/all/main.yml`'da uncomment edilir
- `cert_provider: "vault"` (cluster-wide veya per-host)

---

## Tier 3 — Data Layer (smp-sre pod'dan → 21 data VM)

| # | Playbook | Hedef | Süre |
|---|----------|-------|------|
| 3.1 | `playbooks/common.yml` | tüm data VM'ler | 2 dk |
| 3.2 | `playbooks/certificates.yml` | tüm data VM'ler | 3 dk |
| 3.3 | `playbooks/vault-agent.yml` | tüm data VM'ler | 3 dk |
| 3.4 | `playbooks/sql.yml` | PSQL 3 + ETCD 3 | 5-10 dk |
| 3.5 | `playbooks/nosql.yml` | MONG 3 | 5 dk |
| 3.6 | `playbooks/mq.yml` | RDIS 3 + RBMQ 3 | 5-10 dk |
| 3.7 | `playbooks/storage.yml` | SWFS 3 | 3-5 dk |
| 3.8 | `playbooks/bigdata.yml` | SPRK 3 | 5 dk |
| 3.9 | `playbooks/exporters.yml` | tüm VM'ler | 3 dk |

**3.2 certificates.yml:** Static cert mode için `customers/<env>/certs/` klasöründen kopyala. Vault PKI mode için Vault'tan issue.

**3.3 vault-agent.yml:** Her data VM'de daemon kurulur. `bundle.tpl` pattern (single PKI issue → JSON bundle → atomic split + modulus verify + sudo'lu reload). 90 gün TTL, ~45 günde renew. Kritik: `chmod 0600` (PG/Mongo `0640+postgres:postgres` reddediyor — ZRH 2026-04-27 incident).

**Yararlı playbook'lar (advanced/HA mode):**
- `sql.yml` → PostgreSQL + Patroni HA cluster (etcd DCS)
- `nosql.yml` → MongoDB ReplicaSet
- `mq.yml` → RabbitMQ cluster + Redis Sentinel
- `storage.yml` → SeaweedFS distributed (replication=001 örn.)
- `bigdata.yml` → Spark master + workers (smp-helm/smp-ml chart için optional)

```bash
# smp-sre pod içinde
ansible-playbook -i /smp-ansible/customers/<env>/data.yml \
  /smp-ansible/playbooks/site.yml \
  --vault-password-file /vault-pass/<env>-vault-pass
# site.yml = common + certificates + vault-agent + sql + nosql + mq + storage + bigdata + exporters
```

---

## Tier 4 — API Gateway + SMP Helm

| # | Tool | Hedef | Süre |
|---|------|-------|------|
| 4.1 | `playbooks/apigateway.yml` | 2 APGW (Nginx + keepalived VIP) | 3-5 dk |
| 4.2 | ArgoCD app-of-apps | smp-delivery namespace | 1 dk |
| 4.3 | ArgoCD sync | tüm SMP application charts | 5-15 dk |

**4.1 apigateway.yml:**
- Nginx + keepalived (active/passive)
- VIP `10.x.y.z` (internal NIC)
- `*.aka.sm` wildcard cert (DEV/UAT shared) veya `*.<customer-domain>` Vault PKI issue (prod customer)
- Public DNS: `<env>-{api,app,r,cdn,demo}.aka.sm` → APGW VIP
- Upstream: K8s ingress hostNetwork (`http://<k8s-vip>:80/443`)

**⚠️ STOP point (yeni env için):**
- Cert kaynağı (static `aka.sm` wildcard mı, customer cert mi, Vault wildcard mı) karara göre `customers/<env>/apigateway.yml` içindeki `nginx_tls_*` blokları değiştirilebilir.
- Customer'a özgü vhost listesi (örn: ZRH'nin `app.zurich.local`'i public DNS değildir, CoreDNS hosts plugin gerekir → `coredns_extra_hosts` group var).

**4.2 / 4.3 ArgoCD:**
```bash
# Operator Mac veya smp-sre pod
kubectl apply -f smp-helm/customers/<env>/smp-delivery/parent-app.yaml
# Sonra ArgoCD UI'dan veya CLI: argocd app sync smp-delivery --prune
```

ArgoCD applications (alfabetik):
- elastic-operator (ECK)
- haproxy (data layer LB pod)
- jaeger
- keda
- kube-prometheus (Prometheus + Grafana + Alertmanager + node-exporter + kube-state-metrics)
- longhorn-system (zaten Tier 1'de — burada upgrade için)
- rancher (cluster mgmt UI)
- smp-api (12 chart)
- smp-delivery (ArgoCD self-management)
- smp-observability (ECK ES + Kibana + Jaeger config + OTel collector + APM + Heartbeat)
- smp-router
- smp-sre (zaten Tier 2'de)
- smp-ui
- smp-worker (16 chart)
- vault (zaten Tier 2'de)

---

## Airgap notları

**Source-of-truth:** `gitlab.com/smartmessage/platform-artifacts` (private GitLab repo, deploy token `glpat-...`).

| Asset | Path |
|-------|------|
| RPM packages | Generic packages → yum repos under `/yum/<repo>/el9/` |
| Container images | Container Registry → `registry.gitlab.com/smartmessage/platform-artifacts/<image>:<tag>` |
| Helm chart tarballs | Vendored under `smp-helm/<chart>/charts/<dep>-<ver>.tgz` |
| RKE2 install script + bundles | Generic packages |
| .NET SDK / Erlang / Spark / SeaweedFS binaries | Generic packages |

**Token:** `GITLAB_DEPLOY_TOKEN` env var (CI) veya `gitlab_deploy_token` ansible var (`vault_gitlab_deploy_token` vault.yml'da encrypted).

**Version pinning:** `customers/<env>/group_vars/all/main.yml::smp_version: "2.14.2"` → `releases/v2.14.2.yml` component version manifest'i okur (common role include_vars).

---

## Sıkça Karşılaşılan Hatalar

### 1. RKE2 install script HTTP 401
- **Sebep:** `vault_gitlab_deploy_token` vault.yml'da yok veya placeholder
- **Fix:** `ansible-vault edit customers/<env>/group_vars/all/vault.yml` → real token gir → re-run

### 2. Phase 2 vault-certificates "Authenticate to Vault" timeout
- **Sebep:** `vault_pki_addr` set edilmiş ama Vault henüz yok (Tier 2'den önce çalıştırılırsa)
- **Fix:** `customers/<env>/group_vars/all/main.yml`'da `vault_pki_addr` comment out edilir, Tier 2 bittikten sonra uncomment

### 3. PG start failed — "private key has group access"
- **Sebep:** `chmod 0640 + postgres:postgres` reddediliyor; PG `0600` veya `root:postgres 0640` ister
- **Fix:** `roles/vault-agent/templates/vault-cert-reload.sh.j2`'de `chmod 0600` (smp-ansible@0a43218'den itibaren)

### 4. Bootstrap NIC linkdown after vCenter resize
- **Sebep:** Resize sonrası NIC `connected=False` kalır
- **Fix:** `govc device.connect -vm <VM> ethernet-0`

### 5. Replica WAL ahead of leader (`incomplete snapshot`)
- **Sebep:** Patroni replica timeline divergence (split-brain anı)
- **Fix:** `curl -X POST http://<replica>:8008/reinitialize -d '{"force":true}'` — pg_basebackup'tan reinit

### 6. SeaweedFS S3 cert SAN mismatch (loopback)
- **Sebep:** Exporter localhost'a TLS connect, cert SAN'da localhost yok
- **Fix:** `<svc>_exporter_tls_enabled: false` group var (DEV/ZRH/UAT pattern)

### 7. RabbitMQ `rabbitmq_erlang` repo metadata 401
- **Sebep:** `ansible.builtin.yum_repository` PRIVATE-TOKEN header ekleyemiyor, base package install bütün'ü bloklar
- **Fix:** `roles/rabbitmq/tasks/install.yml`'da `skip_if_unavailable: true` (smp-ansible@3a2b012)

---

## Change Log

| Tarih | Değişiklik |
|-------|------------|
| 2026-04-29 | v1.0 — İlk sürüm. Tier 0-4 install order, ZRH/UAT canlı uygulamadan derlendi. Airgap notları + sık hatalar dahil. |
