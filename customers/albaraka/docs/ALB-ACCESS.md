# Albaraka Katılım Bankası — Technical Operator Access

**Oluşturulma:** 2026-06-20
**Customer:** `albaraka`
**Env:** `prod`
**Inventory:** `customers/albaraka/`

> Bu dosya `customer-docs` ansible role'ü tarafından generate edilir.
> Şu an placeholder içermektedir. Kurulum sonrası yenile:
> `ansible-playbook -i customers/albaraka/data.yml playbooks/docs.yml`
>
> Bu dosya **PAROLA İÇERMEZ** — tüm credential'lar Vault KV'den alınır.

---

## 0. Durum (2026-06-20)

| Bileşen | Durum |
|---------|-------|
| K8s cluster | ✅ Müşteri managed (Ansible skip) |
| Offline bundle | ⏳ v2.14.5 — Harbor push bekleniyor |
| Vault (Shamir) | ⏳ Deploy + init + unseal bekliyor |
| HAProxy (K8s) | ⏳ Vault sonrası deploy |
| KEDA + Observability | ⏳ Deploy bekleniyor |
| ArgoCD smp-delivery | ⏳ Git mirror çözümü netleşince |
| Data layer (Mongo/RMQ/Redis) | ✅ Müşteri managed, exporter kurulacak |

---

## 0.1 Ansible-Vault Password

```
Password file: ~/.config/ansible/albaraka-vault-pass  (operator Mac, chmod 600)
```

```bash
# View:
ansible-vault view customers/albaraka/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass

# Encrypt (vault.yml henüz plaintext ise):
ansible-vault encrypt customers/albaraka/group_vars/all/vault.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass
```

---

## 1. Ansible Playbook Kullanımı

```bash
# Bağlantı testi
ansible -i customers/albaraka/data.yml all -m ping \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass

# Preflight (ortam kontrolü)
ansible-playbook -i customers/albaraka/data.yml playbooks/preflight.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass

# Exporter kurulumu (veri katmanı müşteri managed; exporter-only)
ansible-playbook -i customers/albaraka/data.yml playbooks/exporters.yml \
  --vault-password-file ~/.config/ansible/albaraka-vault-pass
```

> **NOT:** K8s playbook'u SKIP — `k8s.yml` yok (müşteri managed).
> Data layer playbook'u SKIP kurulum için — exporter'lar için çalıştırılabilir.

---

## 2. K8s Erişimi (müşteri cluster)

```bash
# kubeconfig müşteriden al:
# export KUBECONFIG=~/.kube/albaraka.yaml

kubectl get nodes
kubectl get pods -A
kubectl -n smp-secret get pods   # Vault
kubectl -n smp-ingress get pods  # HAProxy
```

---

## 3. Vault (HashiCorp) — Shamir Unseal

```bash
# Vault pod'una bağlan
kubectl -n smp-secret exec -it vault-0 -- vault status

# Unseal (her restart'ta 3 key gerekir):
kubectl -n smp-secret exec -it vault-0 -- vault operator unseal <KEY_1>
kubectl -n smp-secret exec -it vault-0 -- vault operator unseal <KEY_2>
kubectl -n smp-secret exec -it vault-0 -- vault operator unseal <KEY_3>

# Root token ile giriş (sadece acil durum; approle kullan normalde):
kubectl -n smp-secret exec -it vault-0 -- vault login <ROOT_TOKEN>

# Vault UI — NodePort 30820:
http://TODO_K8S_VIP:30820
```

> **Vault unseal key'leri:** 5 adet, threshold=3.
> Her key farklı yetkili kişide ayrı ayrı saklanmalı.
> vault.yml'de şifreli olarak tutulur.

---

## 4. ArgoCD

```bash
# ArgoCD UI — NodePort 31180:
http://TODO_K8S_VIP:31180

# ArgoCD CLI:
argocd login TODO_K8S_VIP:31180 --insecure
argocd app list
argocd app get smp-delivery
```

---

## 5. Data Layer Bağlantıları

### MongoDB (ReplicaSet: smp-rs-prod)

```bash
mongosh "mongodb://10.155.7.211:27017,10.155.7.212:27017,10.155.7.213:27017/?replicaSet=smp-rs-prod&authSource=admin" \
  -u albarakaturk -p $(vault kv get -field=password smp/data_layer/mongo_default)
```

### RabbitMQ

```bash
# Mgmt UI — NodePort 31672 (HAProxy → RMQ)
http://TODO_K8S_VIP:31672
# admin / vault kv get -field=password smp/data_layer/rabbit_default
```

### Redis Sentinel

```bash
redis-cli -h 10.107.33.31 -p 26379 -a <REDIS_PASS> SENTINEL master mymaster
```

### MSSQL (harici: dbosmartmessage01)

```bash
sqlcmd -S TODO_MSSQL_IP,1433 -U sa -P <SA_PASS>
```

---

## 6. Offline Registry (Harbor)

```bash
# Harbor UI:
https://harbor.albaraka.local    # TODO: gerçek URL

# Image listele:
curl -u "robot\$smp-pull:<TOKEN>" \
  https://harbor.albaraka.local/api/v2.0/repositories
```

---

## 7. Notlar — Albaraka'ya Özel

- **Internet yok:** Tüm artifact'lar airgap bundle'dan (v2.14.5).
- **ArgoCD Git mirror:** smp-helm Git repo'su için Harbor OCI / Gitea / Nexus önerilir. Kuruluma başlamadan netleşmeli.
- **TLS:** İlk aşamada devre dışı (`tls_enabled: false`). Vault PKI kurulunca aktif edilecek.
- **Vault Shamir:** Her restart'ta en az 3 key holder koordineli unseal yapmalı. Prosedür dokümante edilmeli.
- **RabbitMQ Erlang:** v27.3.x kullanın — v28 Khepri bug'ı var (v2.14.5 bundle v27 içerir).
