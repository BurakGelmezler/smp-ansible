# PROD Data-Layer BLUE/GREEN Migration — Runbook

PROD `redis` / `rabbitmq` / `mongodb`'yi dev sürümlerine **kesintisiz** taşıma.
Yöntem: in-place upgrade DEĞİL — **9 yeni VM + extend/cutover**. Sebep: mevcut prod
data-layer **Bulutistan-managed** (smp-ansible scope dışı, Vault `vm_root` note:
"exporter side-car only"). Yeni node'lar smp-ansible + Rocky 9.8 ile baştan kuruldu.

## Node envanteri

| Servis | YENİ (blue/green) | ESKİ (Bulutistan-managed, canlı) |
|--------|-------------------|----------------------------------|
| Redis | prd-y-rdis-04/05/06 = `.217/.218/.219` (4c/32G) | prd-y-rdis-01/02/03 = `.174/.175/.176` |
| RabbitMQ | prd-y-rbmq-04/05/06 = `.220/.221/.222` (16c/32G) | prd-y-rbmq-01/02/03 = `.202/.203/.204` |
| MongoDB | prd-y-mong-04/05/06 = `.223/.224/.225` (32c/128G) | prd-y-mong-01/02/03 = `.122/.123/.124` |

Tümü Rocky 9.8, `/mnt/data` ayrı disk (redis 100G, rabbit/mongo 200G). vCenter adı
`Cs_Smart_Message-Prd_Y_<Svc>_0N`. Vault `vm_root`'ta kayıtlı.

## Sürümler

| Servis | ESKİ (canlı) | YENİ Faz 0 kuruldu | Hedef (cutover sonrası) |
|--------|-------------|--------------------|--------------------------|
| Redis | 8.6.1 (RPM) | **8.8.0** (source, GHCR) | 8.8.0 |
| MongoDB | Percona 8.0.19-7 | **Percona 8.0.23-10** (upstream) | 8.0.23-10 |
| RabbitMQ | 4.2.4 + erlang 27.3.4.6, Khepri | **4.2.4 + erlang 27.3.4.6** (github RPM, eski ile birebir) | 4.3.2 + erlang 27.3.4.13 |

> Mongo & Redis hedef sürümde kuruldu (RS/replication karışık-sürüm toleranslı).
> **RabbitMQ cluster aynı major.minor şart** → yeni node'lar 4.2.4 ile kuruldu;
> Faz 1'de mevcut cluster'a join → 6-node → rolling upgrade 4.3.2 → eskiyi düşür.

## Control-node (ansible nereden koşuluyor)

Ansible bu Windows kutusunda çalışmaz (fcntl). **PROD k8s `smp-sre` pod'u** control-node:

```bash
# Vault root token: customers/prod/docs/PROD-ACCESS.md §99.1
TOK=<vault_root_token>; VAULT=http://10.51.165.161:30820
PW=$(curl -s -H "X-Vault-Token:$TOK" "$VAULT/v1/smp/data/infrastructure/vm_root/prd-y-kubm-01" | jq -r .data.data.thor_password)
# thor@kubm-01 SSH (parola PW) → kubectl exec sre pod:
KX='sudo /usr/local/bin/kubectl --kubeconfig /etc/rancher/rke2/rke2.yaml exec -n smp-sre <sre-pod> -c sre --'
# pod hazırlığı (bir kez): repo klonelandı /root/smp-ansible (branch feat/prod-dl-bluegreen),
# ansible-galaxy collection install -r requirements.yml, prod-dl-thor key üretildi.
```

- **prod-dl-thor key**: Vault `smp/data/infrastructure/ssh_keys/prod-dl-thor` (pod `/root/.ssh/`).
- **Creds**: gerçek prod parolaları `smp/data_layer/{redis_default,rabbit_default,mongo_default}`
  (`smp-admin` mount prod'da YOK → password-manager atlanır, creds `-e vault_*_password=` ile).
- **Sertifika**: Vault PKI **token-auth** (`-e vault_pki_auth_method=token vault_root_token=...`).
- **Mirror**: online GHCR (`use_internal_mirror=true`); mongo GHCR'da yok → `-e use_internal_mirror=false` (upstream Percona).

## Faz 0 — DONE (2026-06-24, prod'a dokunmadan)

```bash
# 1) vm-bootstrap (thor user + prod-dl-thor key + NOPASSWD sudo + root SSH disable + hardening)
ansible-playbook -i customers/prod-dl/data.yml playbooks/vm-bootstrap.yml \
  -e ansible_user=root -e ansible_password=<temp-root-pass> -e ansible_ssh_private_key_file=
# sonraki tüm run'lar thor+key (group_vars default).

# 2) Redis (8.8.0, GHCR, standalone — sentinel kapalı)
ansible-playbook -i customers/prod-dl/data.yml playbooks/nosql.yml --limit redis \
  -e use_internal_mirror=true -e vault_root_token=$TOK \
  -e vault_artifact_registry_password=<gh_pat> -e vault_redis_password=<smp/data_layer/redis_default> \
  -e redis_sentinel_enabled=false

# 3) Mongo (Percona 8.0.23-10, upstream, standalone — RS kapalı)
ansible-playbook -i customers/prod-dl/data.yml playbooks/nosql.yml --limit mongodb \
  -e use_internal_mirror=false -e vault_root_token=$TOK \
  -e vault_mongodb_admin_password=<smp/data_layer/mongo_default> -e mongodb_replicaset_enabled=false

# 4) Rabbit (4.2.4 + erlang 27.3.4.6, github RPM ile exact-match, standalone — cluster kapalı)
ansible rabbitmq -b -m dnf -a "name=<erlang-27.3.4.6 el9 rpm url>,<rabbitmq-4.2.4 el8 noarch rpm url> state=present disable_gpg_check=true"
ansible-playbook -i customers/prod-dl/data.yml playbooks/mq.yml --limit rabbitmq \
  -e use_internal_mirror=false -e rabbitmq_version=4.2.4 -e erlang_version=27 \
  -e rabbitmq_admin_user=smartmessage -e vault_rabbitmq_admin_password=<smp/data_layer/rabbit_default> \
  -e vault_root_token=$TOK -e rabbitmq_cluster_enabled=false
```

Faz 0 sonucu: 9 node TLS + firewall + hardened + doğru sürümlerde, **standalone** (cluster
join YOK), exporters kurulu. Mevcut prod cluster'a hiç dokunulmadı.

## Faz 1 — CUTOVER (prod'a değer, ONAY + bakım penceresi + Bulutistan haberi GEREKİR)

> ⚠️ Bu adımlar mevcut canlı cluster'lara dokunur. Henüz yapılmadı.

- **Mongo**: eski primary'de `rs.add` ile yeni 3 üyeyi (votes:0/priority:0) ekle → initial sync →
  oyları aç → primary'yi yeniye `stepDown` → eski 3'ü `rs.remove`. (keyFile eski RS ile aynı olmalı.)
- **Redis**: yeni 3'ü eski master `.176`'ya `replicaof` → sync → Sentinel'i 6 node'a genişlet →
  yeni node'a failover → eskileri çıkar. (app'ler doğrudan node IP'lerine gittiği için Vault
  `data_layer/redis_default` host1/2/3 güncelle + pod restart.)
- **RabbitMQ**: yeni 3 node'u (4.2.4) `rabbitmqctl join_cluster` ile mevcut cluster'a kat → **6-node** →
  rolling upgrade 6→4.3.2 + erlang 27.3.4.13 (node-by-node, Khepri zaten açık) → eski 3'ü çıkar.
  HAProxy backend'i yeni node'lara çevir.
- **Faz 2**: eski node'ları decommission; yeni node'ları kalıcı prod inventory'sine al; mongo/redis
  seed IP'lerini Vault'ta güncelle.

## İlgili
- Inventory: `customers/prod-dl/data.yml` + `group_vars/all/main.yml`
- Mevcut prod data-layer (dokunulmaz): `customers/prod/data.yml` (exporter-only)
- Erişim: `customers/prod/docs/PROD-ACCESS.md`
