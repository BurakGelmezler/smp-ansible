# Vault KV — Cross-Env Parity Matrix

**Canonical source of truth** for `smp/` KV layout across the 5 SmartMessage
clusters (DEV / UAT / PROD / PROD-MTA / ZRH). Last verified: **2026-05-24**.

Drift-check on demand:

```bash
./scripts/vault-drift-check.sh
```

The seed playbook (`playbooks/vault-seed-hierarchy.yml`) is **idempotent** and
**enforces this spec** — running it on a clean cluster recreates exactly the
shape below. Step 6 of that playbook also **deletes deprecated paths** every
run, so once a path is added to the deprecation list it cannot drift back.

---

## 1. Category overview (5 top-level groups)

| Path | Purpose | Tenant |
|------|---------|--------|
| `smp/system/` | Operator-only (root_token, app_token, unseal_keys, ansible_pki_approle) | Operator + bootstrap |
| `smp/infrastructure/` | Cluster-wide infra creds (rke2_token, gitlab/github pull, alertmanager webhooks, ssh_keys/, vm_root/) | Ansible playbooks + alertmanager VSS |
| `smp/certificates/` | TLS materials seeded into Vault (APGW nginx wildcard chain) | `vault-agent` kv-mode pollers on APGW |
| `smp/admin_ui/` | Admin UI passwords (rancher, argocd, grafana, haproxy_stats, ad_bind, env-specific extras) | VaultStaticSecret (VSO) |
| `smp/data_layer/` | App runtime creds (sql_*, mongo_*, redis_*, rabbit_*, elastic, s3_default, ftp_default) | Framework SDK via app_token |

> `smp/identity/*` is **DEV-only by design** — see §5.

---

## 2. Authoritative per-path matrix

✅ = present, expected, in spec • ❌ = must NOT exist (deprecated/drift)
• 🟢 = optional / customer-staged • — = legitimately absent (no consumer)

### `smp/system/`

| Key | DEV | UAT | PROD | PROD-MTA | ZRH | Source |
|-----|:---:|:---:|:----:|:--------:|:---:|--------|
| `root_token` | ✅ | ✅ | ✅ | ✅ | ✅ | `vault-bootstrap` role |
| `app_token` | ✅ | ✅ | ✅ | ✅ | ✅ | `vault-bootstrap` role |
| `vault_unseal_keys` | ✅ | ✅ | ✅ | ✅ | ✅ | `vault-bootstrap` role |
| `ansible_pki_approle` | ✅ | ✅ | ✅ | ✅ | ✅ | `vault-bootstrap` role |
| `vault_admin` | ✅ | — | — | — | — | DEV operator account (legacy) |

> **Schema drift acceptable:** DEV stores unseal keys as `key_1..key_5`
> separate fields; PROD as `keys` JSON array; ZRH as `keys` CSV string.
> Same content, different shape — recovery flow tolerates all three.

### `smp/infrastructure/`

| Key | DEV | UAT | PROD | ZRH | Consumer |
|-----|:---:|:---:|:----:|:---:|----------|
| `ssh_keys/` | ✅ | ✅ | ✅ | ✅ | Ansible playbooks (host-by-host) |
| `vm_root/` | ✅ | ✅ | ✅ | ✅ | Ansible playbooks (per-host root pw) |
| `github_imagepull_dockerconfig` | ✅ | 🟢 | 🟢 | 🟢 | GHCR pull secret (ArgoCD-managed) |
| `alertmanager_ilert` | 🟢 | 🟢 | ✅ | 🟢 | iLert webhook (VSO sync, prom env-dependent) |
| `alertmanager_slack` | 🟢 | 🟢 | ✅ | 🟢 | Slack webhook (VSO sync) |
| `gitlab_deploy_token` | 🟢 | 🟢 | ✅ | 🟢 | Deprecated 2026-05-13 (GitHub'a geçildi) |
| `rke2_token` | 🟢 | 🟢 | ✅ | 🟢 | RKE2 install — yalnız bootstrap'ta seed |

> 🟢 entries are **optional by env state** — value lives in
> `vault.yml` (encrypted) but live KV seeding is on-demand
> (`vault-seed-hierarchy.yml` writes them when ansible vars are set).

### `smp/certificates/`

| Key | DEV | UAT | PROD | ZRH | Notes |
|-----|:---:|:---:|:----:|:---:|-------|
| `apgw_tls` | ✅ | ✅ | ✅ | ✅ | APGW nginx wildcard (leaf+chain+key) |
| `apgw_tls_api` | — | — | — | 🟢 | ZRH-only multi-cert (`smp-api.zurich.com.tr` DigiCert) |
| `apgw_tls_app` | — | — | — | 🟢 | ZRH-only (`smp-app.zurich.com.tr`) |
| `apgw_tls_r` | — | — | — | 🟢 | ZRH-only (`smp-r.zurich.com.tr`) |
| `apgw_tls_cdn` | — | — | — | 🟢 | ZRH-only (`smp-cdn.zurich.com.tr`) |
| `cert_password` | ❌ | ❌ | ❌ | ❌ | **DEPRECATED 2026-05-04** (passwordless PFX) |
| `kestrel_certpassword` | ❌ | ❌ | ❌ | ❌ | **DEPRECATED 2026-05-04** (passwordless PFX) |

> ZRH `apgw_tls_*` multi-cert layout is legitimate: vault-agent role
> default `vault_agent_certs.apgw_{api,app,r,cdn}` supports per-vhost
> DigiCert certs delivered by Zurich Insurance. Active cutover gated by
> `nginx_tls_use_vault_agent: true` (currently `false` — still on aka.sm
> wildcard). Don't delete.

### `smp/admin_ui/`

| Key | DEV | UAT | PROD | ZRH | Notes |
|-----|:---:|:---:|:----:|:---:|-------|
| `rancher`, `argocd`, `grafana`, `haproxy_stats` | ✅ | ✅ | ✅ | ✅ | Always present |
| `ad_bind` | ✅ | ✅ | ✅ | — | LDAP shared bind (ZRH AD ayrı) |
| `kibana`, `jaeger`, `longhorn`, `seaweed_ui`, `prometheus`, `hubble_ui` | 🟢 | 🟢 | ✅ | ✅ | Operator mirror — auth chart-level opsiyonel |
| `elasticsearch` | 🟢 | 🟢 | ✅ | ✅ | ES superuser pw |
| `clickhouse`, `fortify_ci`, `fortify_ssc`, `gitlab_archive`, `github_runner`, `mssql_default`, `mssql_fortify_sa`, `mta_management`, `oracle_system`, `smsc_mockup_smpp`, `sonarqube`, `seaweedfs` | ✅ | — | — | — | **DEV-only** (DEV-spesifik servisler) |

### `smp/data_layer/`

| Key | DEV | UAT | PROD | ZRH | Notes |
|-----|:---:|:---:|:----:|:---:|-------|
| `sql_default`, `sql_replica`, `sql_common_default`, `sql_common_replica`, `sql_admin` | ✅ | ✅ | ✅ | ✅ | PostgreSQL — single per-env password |
| `mongo_default`, `mongo_audience`, `mongo_history`, `mongo_permission` | ✅ | ✅ | ✅ | ✅ | MongoDB tenant DBs |
| `rabbit_default` | ✅ | ✅ | ✅ | ✅ | RabbitMQ default user |
| `redis_default`, `redis_mta` | ✅ | ✅ | ✅ | ✅ | Redis default + MTA tenant |
| `elastic` | ✅ | ✅ | ✅ | ✅ | Elasticsearch superuser |
| `s3_default` | ✅ | ✅ | ✅ | ✅ | SeaweedFS S3-compatible creds |
| `ftp_default` | — | — | ✅ | ✅ | FTP-server-of-record envlerinde |

---

## 3. Drift guard — `Step 6` in `vault-seed-hierarchy.yml`

The seed playbook explicitly **deletes** these paths every run (idempotent —
204 if existed, 404 if absent):

| Deprecated path | Removed | Reason |
|-----------------|---------|--------|
| `smp/certificates/cert_password` | 2026-05-04 | Passwordless PFX (`.NET` reads PFX without `-p`) |
| `smp/certificates/kestrel_certpassword` | 2026-05-04 | Same |
| `smp/data_layer/cert_password` | 2026-05-04 | Wrong category + deprecated |
| `smp/data_layer/kestrel_certpassword` | 2026-05-04 | Wrong category + deprecated |

To add a new deprecated path:

1. Append `category/key` to `vault-seed-hierarchy.yml` Step 6 loop.
2. Add a row to §3 of this doc with date + reason.
3. Run `ansible-playbook playbooks/vault-seed-hierarchy.yml` on each env.
4. Verify with `./scripts/vault-drift-check.sh`.

---

## 4. `smp/identity/*` — DEV-only by design

| Path | DEV | UAT | PROD | ZRH | Consumer |
|------|:---:|:---:|:----:|:---:|----------|
| `api_ext_client_dev` | ✅ | — | — | — | DEV Swagger UI bookmarklet (`customer_swagger_bookmarklet` in `customers/dev/group_vars/all/main.yml`) |
| `client_sm_journey` | ✅ | — | — | — | `smp-journeybuilder-wrk` — only deployed in DEV (Journey Builder MVP not yet on UAT/PROD/ZRH) |

This is **not drift**. The VSS entries in `customers/dev/values/vault-secret-syncs.yaml`
(`identity-api-ext-client` + `identity-client-sm-journey`) are intentionally
absent from the UAT/PROD/ZRH `vault-secret-syncs.yaml` because:

1. UAT/PROD/ZRH create OAuth clients via IdentityServer admin UI (customer-specific).
2. Journey Builder helm subchart `smp-engine.enabled: false` in those envs.

When/if Journey Builder rolls out to other envs:

1. Add `customer_vault_syncs` entries to `customers/<env>/values/vault-secret-syncs.yaml`.
2. Seed `smp/identity/client_sm_journey` in that env's Vault.
3. Re-verify with `./scripts/vault-drift-check.sh` after adding to seed spec.

---

## 5. Operator runbook

### Add a new path to spec

Edit `playbooks/vault-seed-hierarchy.yml` → `vault_seed_entries` list → add
the entry under the right category. Provide a `var_name` or `literal` source.
Run the playbook once per env.

### Deprecate a path

Add the path to `Step 6` loop in `vault-seed-hierarchy.yml` AND to §3 of
this doc. Run the playbook once per env. Verify with the drift script.

### Verify parity right now

```bash
cd smp-ansible
./scripts/vault-drift-check.sh
```

### Manual deletion (one-off, do not skip the spec update)

```bash
ROOT=$(ansible-vault view --vault-password-file ~/.config/ansible/<env>-vault-pass \
  customers/<env>/group_vars/all/vault.yml | awk -F'"' '/^vault_root_token:/{print $2}')
KUBECONFIG=~/.kube/<env>-config kubectl exec vault-0 -n smp-secret -- \
  sh -c "VAULT_TOKEN=$ROOT VAULT_ADDR=http://127.0.0.1:8200 \
         vault kv metadata delete smp/<category>/<key>"
```

⚠️ Manual deletion alone is **not enough** — if the path isn't in Step 6
the next operator who re-seeds will recreate it (drift comes back). Always
update the playbook spec.
