# SmartMessage Platform — Albaraka Katılım Bankası Kurulum Raporu

**Müşteri:** Albaraka Katılım Bankası
**SMP Versiyon:** v2.14.5 (offline/airgap bundle)
**Inventory:** `customers/albaraka/`
**Oluşturulma:** 2026-06-20

---

## §1. Ortam Özeti

| Alan | Değer |
|------|-------|
| Ortam tipi | PROD — offline/airgap (internet yok) |
| SMP versiyonu | v2.14.5 |
| Offline registry | Harbor (`harbor.albaraka.local`) |
| Yum mirror | `yumserver.albaraka.local` |
| API Gateway | K8s HAProxy Helm chart (VM Nginx yok) |
| TLS | İlk aşamada devre dışı → Vault PKI sonrası aktif |
| Vault unseal | Shamir (5 share, threshold=3) |

---

## §2. Zurich'ten Mimari Farklar

| Alan | Zurich | Albaraka |
|------|--------|---------|
| Internet | Var | **YOK — offline bundle** |
| Offline registry | Hayır (GHCR) | **Harbor (airgap)** |
| API Gateway | VM Nginx + Keepalived | **K8s HAProxy Helm** |
| Veritabanı | PostgreSQL (Patroni) | **MSSQL + Oracle (harici)** |
| etcd | Evet (Patroni DCS) | **Yok (PostgreSQL yok)** |
| Vault unseal | AWS KMS (auto) | **Shamir manual** |
| NoSQL | MongoDB RS | MongoDB RS |
| Cache | Redis Sentinel | Redis Sentinel |
| MQ | RabbitMQ Cluster | RabbitMQ Cluster |
| TLS | Vault PKI | **İlk aşamada SSL'siz** |

---

## §3. Kurulum Sırası

Mevcut durum (2026-06-21): K8s + SMP servisleri + smp-sre + Vault pod'ları kurulu.
Vault pod'ları 0/1 Running (init bekleniyor). Sıradaki adım: Vault init + seed.

```bash
# ──────────────────────────────────────────────
# ADIM 1 — Vault Init (pod'lar 0/1, henüz init edilmemiş)
# ──────────────────────────────────────────────
ansible-playbook -i customers/albaraka/k8s.yml playbooks/vault-bootstrap.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass \
  --tags init
# Çıktı: stdout + /tmp/vault-bootstrap-keys.yml
#   vault_root_token: "hvs.xxx..."
#   vault_unseal_keys: [...]

# → Çıktıyı customers/albaraka/group_vars/all/vault.yml'e kopyala
# → ansible-vault encrypt customers/albaraka/group_vars/all/vault.yml \
#       --vault-password-file ~/.config/ansible/albaraka-vault-pass

# ──────────────────────────────────────────────
# ADIM 2 — Vault Unseal + PKI + AppRole + K8s Auth
# ──────────────────────────────────────────────
ansible-playbook -i customers/albaraka/k8s.yml playbooks/vault-bootstrap.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass
# vault.yml şifrelenmiş → bootstrap devam eder:
#   - 3 pod unseal (vault_unseal_keys[:3] kullanılır)
#   - PKI Root CA + Intermediate CA
#   - 7 PKI role, AppRole (ansible-pki), K8s auth (VSO)
# Idempotent — tekrar çalıştırılabilir.

# ──────────────────────────────────────────────
# ADIM 3 — Vault KV Seed (data_layer + admin_ui + infrastructure + ...)
# ──────────────────────────────────────────────

# 3a. HAProxy stats şifresini ÖNCE elle yaz (seed playbook generate eder, var okumaz):
kubectl -n smp-secret exec -it vault-0 -- \
  vault kv put smp/admin_ui/haproxy_stats \
    username=admin password=YKvEISvLduWlYOeOeomJ

# 3b. Hierarchy seed (tüm data_layer + admin_ui + system + infrastructure + identity):
ansible-playbook -i customers/albaraka/k8s.yml playbooks/vault-seed-hierarchy.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass \
  -e password_manager_allow_generate=true
# password_manager_allow_generate=true: grafana/argocd/kibana/prometheus admin_ui
# şifreleri rastgele oluşturulur (henüz bilinmiyor). haproxy_stats zaten Vault'ta
# olduğu için dokunulmaz (idempotent).

# 3c. sql_admin — MSSQL SA şifresi gelince elle (Ansible seed'de yok):
# kubectl -n smp-secret exec -it vault-0 -- \
#   vault kv put smp/data_layer/sql_admin password="<MSSQL_SA_SIFRESI>"

# ──────────────────────────────────────────────
# ADIM 4 — Doğrula
# ──────────────────────────────────────────────
kubectl -n smp-secret exec -it vault-0 -- vault kv list smp/data_layer/
kubectl -n smp-secret exec -it vault-0 -- vault kv get smp/data_layer/sql_default
kubectl -n smp-secret exec -it vault-0 -- vault kv get smp/data_layer/mongo_default
kubectl -n smp-secret exec -it vault-0 -- vault kv get smp/admin_ui/haproxy_stats

# ──────────────────────────────────────────────
# ADIM 5 — Exporters (data layer VM'lerinde, her zaman çalıştırılabilir)
# ──────────────────────────────────────────────
ansible-playbook -i customers/albaraka/data.yml playbooks/exporters.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass
```

---

## §4. Data Katmanı

### §4.1 Servis Topolojisi

| Servis | Topoloji | Notlar |
|--------|---------|--------|
| MongoDB | 3-node ReplicaSet (smp-rs-prod) | admin user: albarakaturk (authSource=admin) |
| RabbitMQ | 3-node Cluster | vhost: smp_albaraka_prod |
| Redis | 3-node Sentinel | |
| MSSQL 2025 | Harici (dbosmartmessage01:1433) | Ansible: install + exporter |

### §4.2 Disk Uyarısı

> Zurich'te /data/* → 37G root disk doldu (provisioning anomalisi). Migration gerekti.
> Albaraka'da baştan doğru set et: büyük veri diskini `/mnt/data`'ya mount et.

```bash
# Her data VM'de kurulum öncesi doğrula:
df -h && lsblk
```

`data.yml`'deki `*_data_dir` override'ları `/mnt/data/*` şeklinde tanımlı.

---

## §5. K8s Katmanı

RKE2 + Cilium + Longhorn + kube-vip (VIP: TODO_K8S_VIP).

```
k8s.yml:
  kube_master: alb-y-kubm-01/02/03  → TODO IP'ler
  kube_worker: alb-y-kubw-01/02/03  → TODO IP'ler
```

---

## §6. Vault (Shamir Unseal)

AWS KMS yok — Shamir manual unseal.

```bash
kubectl -n smp-secret exec -it vault-0 -- vault operator init \
  -key-shares=5 -key-threshold=3

# Çıktı:
#   Unseal Key 1: ...
#   Unseal Key 2: ...
#   Unseal Key 3: ...
#   Unseal Key 4: ...
#   Unseal Key 5: ...
#   Initial Root Token: ...

# vault.yml'e yaz → ansible-vault encrypt et
# Her restart'ta 3 farklı key holder koordineli unseal yapmalı
```

---

## §7. API Gateway

Zurich'in aksine Albaraka'da DMZ'de VM Nginx yoktur. `apigateway.yml` yok.
Ingress K8s içinde **HAProxy Helm chart** olarak çalışır.

```
Müşteri Firewall → K8s NodePort → HAProxy (K8s pod) → Servisler
```

---

## §8. Offline Bundle (v2.14.5)

```bash
# Jump host (internet erişimi var):
oras pull ghcr.io/smartmessage/airgap-bundle/images:2.14.5
oras pull ghcr.io/smartmessage/airgap-bundle/data-layer:2.14.5
oras pull ghcr.io/smartmessage/airgap-bundle/vendor-rpms:2.14.5
oras pull ghcr.io/smartmessage/airgap-bundle/helm:2.14.5
bash reassemble-bundle.sh

# Albaraka ortamında:
export HARBOR_URL=harbor.albaraka.local
export HARBOR_USER=robot$smp-pull
export HARBOR_PASS='...'
bash customer-push-to-harbor.sh
```

---

## §9. Açık Maddeler

| # | Madde | Durum |
|---|-------|-------|
| 1 | K8s node IP'leri → k8s.yml | ⏳ Müşteriden bekleniyor |
| 2 | Mongo IP'leri → data.yml | ✅ 10.155.7.211/212/213 |
| 3 | Redis IP'leri → data.yml | ✅ 10.107.33.31/32/33 |
| 4 | RabbitMQ node IP'leri → data.yml | ⏳ HAProxy VIP=10.107.33.40 biliniyor, node IP'leri eksik |
| 5 | MSSQL FQDN → data.yml | ✅ rota_prod.albarakaturk.local |
| 6 | DNS IP'leri → main.yml dns_servers | ⏳ Müşteriden bekleniyor |
| 7 | K8s VIP → main.yml + k8s.yml | ⏳ Müşteriden bekleniyor |
| 8 | NIC adı → k8s.yml rke2_vip_interface | ⏳ Müşteriden bekleniyor |
| 9 | Harbor URL + robot account token → vault.yml | ⏳ Müşteriden bekleniyor |
| 10 | Yum/OS mirror URL → main.yml | ⏳ Müşteriden bekleniyor |
| 11 | MSSQL SA password → vault.yml vault_mssql_sa_password | ⏳ Albaraka DBA'dan alınacak |
| 12 | RabbitMQ admin user şifresi → vault.yml vault_rabbitmq_admin_password | ⏳ Müşteriden bekleniyor |
| 13 | License signing key → vault.yml (HQ key) | ⏳ HQ'dan alınacak |
| 14 | sql_admin path → manuel seed (Ansible seed yok) | ⏳ SA şifresi gelince elle: vault kv put smp/data_layer/sql_admin password=<SA_PASS> |
| 15 | admin_ui/haproxy_stats → seed öncesi manuel (⚠️) | ⏳ vault kv put smp/admin_ui/haproxy_stats username=admin password=YKvEISvLduWlYOeOeomJ |
| 16 | ArgoCD Git mirror çözümü | ⏳ Harbor OCI / Gitea |
| 17 | vault.yml şifreleme → ansible-vault encrypt | ⏳ Kalan TODO'lar doldurulunca |

---

## §10. Sürüm Sabitlemeleri (v2.14.5)

| Bileşen | Versiyon | Not |
|---------|----------|-----|
| RKE2 | v1.36.1+rke2r2 | |
| MongoDB | 8.0 | |
| RabbitMQ | 4.3.2 | ⚠️ Erlang 27.x zorunlu (28'de Khepri bug) |
| Redis | 8.8.0 | |
| MSSQL | 2025 | |
| etcd | 3.6.10 | ⚠️ 3.5→3.6 storage format değişti |
| Vault | v2.0.2 | Shamir seal |
| ArgoCD | v3.4.2 | |
| HAProxy | 3.4.0 | |
| KEDA | 2.19.0 | |
| Longhorn | v1.11.1 | |
| Helm | v4.1.4 | ⚠️ v2 chart'lar deprecated |

---

*Rapor güncelleme tarihi: 2026-06-20*
