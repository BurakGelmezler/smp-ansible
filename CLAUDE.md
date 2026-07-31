# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository purpose

Ansible automation for the SmartMessage platform infrastructure: data layer (PostgreSQL, MongoDB, RabbitMQ, Redis, Dragonfly, SeaweedFS, Oracle, MSSQL, IBM MQ, Kafka, Spark, ClickHouse, NFS), Nginx API gateway (basic + Keepalived HA), Kubernetes (RKE2), TLS/PKI (static certs or Vault-issued), and Prometheus exporters. Targets Rocky Linux / RHEL 9.x (root SSH) — data-layer + SeaweedFS/Spark/Nginx roles also support Ubuntu 24.04 (Debian family, `ansible_os_family == "Debian"` branches; first customer: AlternatifBank, 2026-07-29). See [README.md](README.md) for the canonical feature matrix.

## Common commands

Bootstrap:
```bash
ansible-galaxy collection install -r requirements.yml
```

Every environment has **three inventory files**: `data.yml` (all data-layer groups), `apigateway.yml` (Nginx), `k8s.yml` (Kubernetes). Data-layer playbooks are split by category:

```bash
# Data layer — categorized playbooks, each self-contained (imports common + certificates)
ansible-playbook -i customers/dev/data.yml playbooks/sql.yml        # pg + oracle + mssql
ansible-playbook -i customers/dev/data.yml playbooks/mq.yml         # rabbitmq + ibmmq + kafka
ansible-playbook -i customers/dev/data.yml playbooks/nosql.yml      # mongodb + redis + dragonfly
ansible-playbook -i customers/dev/data.yml playbooks/storage.yml    # seaweedfs only (NFS role removed 2026-04-20)
ansible-playbook -i customers/dev/data.yml playbooks/bigdata.yml    # spark + clickhouse
ansible-playbook -i customers/dev/data.yml playbooks/site.yml       # all 5 categories

# API Gateway + Kubernetes — separate inventory files
ansible-playbook -i customers/dev/apigateway.yml playbooks/apigateway.yml
ansible-playbook -i customers/dev/k8s.yml        playbooks/kubernetes.yml

# Other environments follow the same pattern under customers/<name>/
ansible-playbook -i customers/zurich/data.yml       playbooks/site.yml
ansible-playbook -i customers/zurich/apigateway.yml playbooks/apigateway.yml

# Surgical / cross-cutting
ansible-playbook ... --tags postgresql --limit postgresql
ansible-playbook ... --check -v
ansible -i customers/<env>/data.yml all -m ping
```

Canonical install order for a new env: `preflight.yml` → `site.yml` (data layer) → `apigateway.yml` → `kubernetes.yml`. See [docs/komutlar.md](docs/komutlar.md) for the prod runbook.

Validation / helpers:
```bash
scripts/validate-basic.sh              # single-instance-mode checks
scripts/validate-advanced.sh           # HA-cluster checks
scripts/inject-inventory.sh [env]      # LEGACY — writes to the removed inventory/<env>/ layout; needs migration to customers/<env>/ before use
scripts/generate-local-certs.sh        # local self-signed certs into certs/
scripts/vault-pki-setup.sh             # bootstrap two-tier Vault PKI
```

All environments live under `customers/<name>/` (the old `inventory/<env>/` tree was removed): `dev` (SM internal), `uat`, `prod`, `prod-dl`, `prod-mta`, plus customer envs (`zurich`, `albaraka`, `isbank`, `migros`, `vakifkatilim`).

## Architecture

**Deployment modes drive role behavior.** Every role branches on `deployment_mode` (set in inventory `all.vars`):
- `basic` — each service runs a single instance (no Patroni, ReplicaSet, cluster, Sentinel, or VIP). K8s: 1 master + 3 worker. Defaults in [group_vars/basic.yml](group_vars/basic.yml). VM count is independent of mode — services can share a VM or have dedicated VMs.
- `advanced` — HA cluster per service (Patroni + etcd DCS, Mongo ReplicaSet, RMQ cluster, Redis Sentinel, Keepalived VIP for Nginx). K8s: 3 master + 3+ worker. Defaults in [group_vars/advanced.yml](group_vars/advanced.yml).

**Inventory layout** (`customers/<name>/` for every environment — SM internal envs included): every environment has the same three-file structure:
- `data.yml` — all data-layer groups (pg, mongo, rmq, redis, dragonfly, seaweedfs, etcd + optional oracle/mssql/ibmmq/kafka/spark/clickhouse)
- `apigateway.yml` — Nginx API Gateway (group name is `apigateway`)
- `k8s.yml` — Kubernetes cluster

Optional services are **opt-in by group presence**: if the inventory defines an `oracle:` group, Oracle is installed; remove the group to skip. Same for mssql, ibmmq, kafka, spark, clickhouse.

**Host naming convention:** `<env>-<dc>-<role>-<nn>` lowercase — e.g. `dev-x-psql-01`, `prd-y-kubm-01`, `zrh-y-mong-03`. DC code is 1 letter (`x` = SM internal, `y` = SM PROD / Bulutistan for Zurich). Role codes are 4 chars (`psql`, `mong`, `rbmq`, `rdis`, `drgf`, `swfs`, `nfss`, `etcd`, `kubm`, `kubw`, `msql`, `orcl`, `ibmq`, `kfka`, `sprk`, `clch`, `apgw`, `sftp`). Real VM hostnames (vCenter) may differ; inventory key is for Ansible only.

**Variable precedence matters here.** `ansible_dns`/DNS-related facts get overridden by inventory `all.vars`. A recurring fix (documented in [docs/hatalar_cozumler.md](docs/hatalar_cozumler.md)) is: DNS/timezone/hostname live in `customers/<env>/data.yml` `all.vars` (or `customers/<env>/group_vars/all/main.yml`), not in `group_vars/all.yml`, because gathered facts can shadow group_vars but not inventory vars. The `common` role also drops `/etc/NetworkManager/conf.d/99-no-dns.conf` so NetworkManager does not overwrite `/etc/resolv.conf` after Ansible sets it. DNS tasks must run **before** any `dnf install` in the common role, or fresh hosts fail to resolve `mirrors.rockylinux.org`.

**Playbook structure — category-based, self-contained.**
- `common.yml` — OS preparation (runs `common` role on all hosts).
- `certificates.yml` — TLS cert distribution (static or Vault PKI, branches on `cert_provider`).
- `sql.yml`, `mq.yml`, `nosql.yml`, `storage.yml`, `bigdata.yml` — each imports `common.yml` + `certificates.yml` then installs its service subset + matching exporters. Self-contained. (`storage.yml` = SeaweedFS only; the NFS server role was removed 2026-04-20 — Longhorn covers K8s block storage, SeaweedFS covers file/object sharing.)
- `site.yml` — master playbook, imports all 5 categories in order. "Install everything" for data layer.
- `apigateway.yml`, `kubernetes.yml` — targeted infrastructure playbooks (separate inventory files).
- `exporters.yml` — re-run exporters only without touching services.
- `preflight.yml` — connectivity / env sanity check.
- `vault-bootstrap.yml`, `vault-certificates.yml` — Vault init + PKI issue.
- `hostname-rename.yml` — utility to sync OS hostname with inventory key.

Service groups (`postgresql`, `mongodb`, `rabbitmq`, `redis`, `dragonfly`, `seaweedfs`, `oracle`, `mssql`, `ibmmq`, `kafka`, `spark`, `clickhouse`, `etcd`, `apigateway`, `kube_master`, `kube_worker`, `exporters`) are conventional — a host must be in the matching inventory group for its role to run. `--tags` filter phases; `--limit` filters hosts; use both together for surgical reruns.

**TLS has two providers selected by `cert_provider`:**
- `static` → [roles/certificates](roles/certificates) copies pre-generated PEMs from `certs/` (GoDaddy wildcards, internal CA, or per-service certs named `{service}.{env}.smp.*`).
- `vault` → [roles/vault-certificates](roles/vault-certificates) issues from a Vault PKI mount (two-tier CA: Root → Intermediate, set up by `scripts/vault-pki-setup.sh`). Roles available: `data-cluster-svr-cli`, `data-server-only`, `data-client-only`, `kestrel-app`, `ingress-tls`.
- Nginx falls back to self-signed if neither is configured.

Guard: `tls_enabled | default(true)` and `cert_provider | default('static')` — so disabling TLS or switching providers is a variable toggle, not a playbook edit.

**Vault bootstrap is its own playbook.** [playbooks/vault-bootstrap.yml](playbooks/vault-bootstrap.yml) (and the `vault-bootstrap` role) handles init/unseal/PKI setup. Unseal ordering is leader-first → join followers → unseal followers. Sealed-pod filtering and `failed_when: false` on unseal are deliberate — don't revert them.

**Inventory generation.** `server_ips.json` (at repo root) is the source of truth for host IPs/credentials across environments. `scripts/inject-inventory.sh` is **LEGACY**: it still writes to the removed `inventory/<env>/` layout and must not be run until it is migrated to `customers/<env>/` (see the warning header in the script). Until then, edit `customers/<env>/{data,k8s,apigateway}.yml` by hand and keep `server_ips.json` in sync as the IP reference.

## Conventions to preserve

- **PostgreSQL roles 2026-05-10 cleanup:** DEV/UAT/ZRH PG'lerde sadece `postgres` (superuser), `smp_app` (k8s pod app user, data-plane only), ve `replicator` (HA) bırakıldı. `odc` + `smdev_*_usr` + `smpdev_campaign_usr` + `smp_uat` REASSIGN OWNED → DROP USER. PROD'a dokunulmadı; oradaki legacy per-DB owner roles (smpcampaign/smpidentity/smpcontent/smpjourney/smpsecure1/smpstorage) intact, çünkü pre-K8s-tenant data onlara bağlı. **DONE (verified 2026-07-07):** `postgresql_users` ansible var'ı dev/uat/zurich group_vars'da güncellendi — sadece `smp_app` tanımlı, `playbooks/sql.yml` re-run `odc`'yi yeniden oluşturmaz. Vault canonical path **`smp/data_layer/sql_{default,replica,common_default,common_replica,admin}` only** (postgres superuser key = `sql_admin`, NOT `sql_postgres` — ansible `vault_postgresql_admin_password` lookup `data_layer/sql_admin` arar) — env-specific Sql_* paths deleted 2026-05-10, must not be recreated. Pod connection 4 ortamda `sqlDbUser: smp_app` (Helm chart `smp-{api,worker,router}/values-postgre-*.yaml`).
- Role tasks split by concern: `install.yml`, `configure.yml`, `tls.yml`, `users.yml`, plus mode-specific files (e.g. `patroni.yml` for PG HA). Put new logic in the matching file; don't stuff everything into `main.yml`.
- Every service role has a matching exporter role wired into its category playbook. New data roles should follow the same pattern.
- `become: true` at play level, root via sudo ([ansible.cfg](ansible.cfg)). Pipelining + ControlMaster are enabled — fact caching goes to `/tmp/ansible_facts`.
- Kubernetes: RKE2 only ([roles/kubernetes](roles/kubernetes)). kubeadm support removed — DEV/UAT/PROD all standardized on RKE2.
- Most comments, task names, and docs are Turkish. Match the existing language of the file you edit.
- API Gateway **orchestration layer** naming = `apigateway` (playbook, inventory file, inventory group). **Software** = `nginx` (role dir, role variable prefix, OS daemon user/group). **Host short code** = `apgw` (4-char, used in inventory host keys).

## Things that have bitten this project before

- NetworkManager silently restoring the old DNS after `/etc/resolv.conf` was written correctly.
- Task ordering in `common`: DNS/NM config must precede `dnf install`.
- Vault unseal ordering (leader before followers) and sealed-pod filter.
- RHEL/Rocky: `swap off`, `br_netfilter`/`overlay` modules, and sysctl (`net.bridge.bridge-nf-call-iptables`, `vm.max_map_count`, `vm.overcommit_memory=1`, `vm.swappiness=1`) are prerequisites enforced by `common` + `kubernetes` prereqs.

## Reference archives

- [docs/reference/apigateway/dev-apgw-01/](docs/reference/apigateway/dev-apgw-01/) — pre-Ansible snapshot of the DMZ nginx host. **Historical, not active.** The role + `customers/dev/apigateway.yml` produce the current config.
