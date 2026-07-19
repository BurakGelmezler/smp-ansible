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
| `smp/security/` | Cross-service **shared** security secrets (`ratelimit_internal_header_secret`) | Framework SDK via app_token |

> `smp/identity/*` is **DEV-only by design** — see §5.
> `smp/security/*` is **rolling out** (added 2026-07-19) — see §6.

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

## 4. `smp/identity/*` — Cross-env parity (since 2026-05-24)

Previously DEV-only. Path-parity rolled out to UAT/PROD/ZRH 2026-05-24 so
Journey Builder rollout to those envs only needs `smp-engine.enabled: true`
(no vault seed scramble).

| Path | DEV | UAT | PROD | ZRH | Consumer |
|------|:---:|:---:|:----:|:---:|----------|
| `api_ext_client_<env>` | ✅ `_dev` | ✅ `_uat` | ✅ `_prod` | ✅ `_zurich` | Per-env Swagger / operator ext API client. DEV path consumed by `customer_swagger_bookmarklet` (browser bookmarklet auto-fill); UAT/PROD/ZRH operators can wire their own bookmarklet OR use admin UI. |
| `client_sm_journey` | ✅ | ✅ | ✅ | ✅ | `smp-journeybuilder-wrk` worker — currently deployed only in DEV (`smp-engine.enabled: false` elsewhere). Path pre-seeded so activation is one-flag. |

### Activation prerequisites per env

For these vault values to actually authenticate against IdentityServer:

1. **Create matching client in IdentityServer admin UI** for each env:
   - `client_id` = exact value in vault (e.g. `API_EXT_CLIENT_ProdAccount`, `smjourney_internal`)
   - `client_secret` = exact value in vault (`vault kv get -field=client_secret smp/identity/<path>`)
   - Grant types / scopes per use case (client_credentials for `smjourney_internal`).
2. **Rotate the secret** if you create the IdentityServer client first with a
   different secret — `vault kv put smp/identity/<path> client_id=... client_secret=<from-IDS>`,
   then `ansible-vault edit customers/<env>/group_vars/all/vault.yml` to keep
   it in sync (`vault_identity_*_secret` fields).
3. **Journey Builder rollout only**: flip `smp-engine.enabled: true` in the
   relevant env's `smp-worker/values-postgre-<env>.yaml`.

### Seed source of truth

Each env's `vault.yml` (encrypted) holds:

```
vault_identity_api_ext_client_id:        "API_EXT_CLIENT_<Env>Account"
vault_identity_api_ext_client_secret:    "<32-char hex>"
vault_identity_client_sm_journey_id:     "smjourney_internal"
vault_identity_client_sm_journey_secret: "<32-char hex>"
```

`playbooks/vault-seed-hierarchy.yml` reads these and writes:

```
smp/identity/api_ext_client_{{ env | lower }}   # api_ext_client_dev / _uat / _prod / _zurich
smp/identity/client_sm_journey                  # same path in all envs
```

### VSS consumers (helm)

`customers/<env>/values/vault-secret-syncs.yaml` has 2 entries each:

```yaml
- name: identity-api-ext-client
  namespace: smp-api
  vaultPath: identity/api_ext_client_<env>
  destinationSecret: identity-api-ext-client-from-vault

- name: identity-client-sm-journey
  namespace: smp-worker
  vaultPath: identity/client_sm_journey
  destinationSecret: identity-client-sm-journey-from-vault
```

Note: `identity-client-sm-journey-from-vault` K8s secret appears in
`smp-worker` namespace but is **orphan until** `smp-journeybuilder-wrk`
deployment is enabled (`smp-engine.enabled: true`). No pod restart impact.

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

---

## 6. `smp/security/*` — shared cross-service secrets (since 2026-07-19)

| Key | DEV | UAT | PROD | ZRH | Consumer |
|-----|:---:|:---:|:----:|:---:|----------|
| `ratelimit_internal_header_secret` | 🟢 | 🟢 | 🟢 | 🟢 | Framework SDK → `SmartMessageSettings.Parameters["RateLimit.InternalHeaderSecret"]` |

Field: `password`. KV v2 read path: `smp/data/security/ratelimit_internal_header_secret`.

Introduced by `smp.framework-repo` PR #656. Consumers are framework PR #565
(rate-limit bypass secret — previously compiled into the framework binary) and
PR #568 (`x-account-id` tenant spoofing guard). Both are **fail-closed**: with
no value the bypass stays off and `x-account-id` is ignored. A *missing* path is
therefore safe; a *wrong* path is not.

### Why this key is never auto-generated

`vault-seed-hierarchy.yml` seeds this entry with `source: var`, **not**
`generate_or_var` — so even a fresh install run with
`-e password_manager_allow_generate=true` will not invent a value; it fails and
tells the operator to fill it in.

The reason is that this is a **shared** secret: the calling service and the
receiving service must observe the *same* value. During the rollout window,
services not yet bumped to the new framework still use the constant compiled
into their binary. If Ansible wrote a random value into Vault, the two sides
would stop matching and cross-service calls would break.

### Rollout order

1. Operator adds the var to `customers/<env>/group_vars/all/vault.yml`
   (ansible-vault encrypted):
   ```yaml
   vault_security_ratelimit_internal_header_secret: "<operator-supplied>"
   ```
   During the transition this must equal the constant already compiled into the
   not-yet-bumped framework binaries.
2. `ansible-playbook -i customers/<env>/k8s.yml playbooks/vault-seed-hierarchy.yml \
   --vault-password-file=~/.config/ansible/<env>-vault-pass`
   → creates `smp/security/ratelimit_internal_header_secret`. Idempotent: an
   existing key is preserved, never overwritten.
3. Bump the services to the new framework.
4. Only once every service is bumped, rotate the value (Vault `kv put` + update
   `vault.yml`) — no one is reading the compiled-in constant any more.

Legacy compat writers (Step 4b flat path, Step 4c env-prefixed path) do **not**
apply to this category — both are guarded on `item.category == 'data_layer'`.
`security/` is a new path; old framework binaries never read it.

> Not yet in `scripts/vault-drift-check.sh` `REQUIRED_ALL_ENVS` — that would
> report false MISSING drift in every env until step 1 is done everywhere. Add
> it once all envs are seeded.
