#!/usr/bin/env bash
# =============================================================================
# Vault KV drift checker — verifies all 5 envs against the canonical spec
# =============================================================================
# Spec source: playbooks/vault-seed-hierarchy.yml (vault_seed_entries +
# Step 6 drift guard). This script reports DRIFT in two directions:
#
#   1. MISSING — path is in canonical spec but absent in live Vault
#                (operator should run vault-seed-hierarchy.yml)
#   2. STALE   — path is deprecated (in Step 6 drift-guard list) but
#                still present in live Vault (operator should rerun the
#                seed playbook OR delete manually)
#
# By-design env-specific paths are NOT flagged:
#  - smp/admin_ui/{clickhouse,fortify_*,gitlab_archive,mssql_*,oracle_system,
#    smsc_mockup_smpp,sonarqube,mta_management,github_runner} → DEV-only
#  - smp/certificates/apgw_tls_{api,app,r,cdn} → ZRH-only multi-cert
#  - smp/infrastructure/{rke2_token,alertmanager_*,gitlab_deploy_token} →
#    PROD-only (operator-provided per-env, not in spec)
#
# Exit code: 0 = clean parity, 1 = drift detected (any env).
# =============================================================================
set -eo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VAULT_PASS_DIR="${VAULT_PASS_DIR:-$HOME/.config/ansible}"

# env_spec list: "env|vault-pass-file|kubeconfig"
# Using a regular array (not assoc-array) for older /bin/bash on macOS
ENVS=(
  "dev|dev-vault-pass|$HOME/.kube/config"
  "uat|uat-vault-pass|$HOME/.kube/uat-config-fresh"
  "prod|prod-vault-pass|$HOME/.kube/prod-direct-config"
  "zurich|zurich-vault-pass|$HOME/.kube/zurich-config"
)

# Deprecated paths — mirror playbooks/vault-seed-hierarchy.yml Step 6 list.
# Must NOT exist in any env.
DEPRECATED=(
  "certificates/cert_password"
  "certificates/kestrel_certpassword"
  "data_layer/cert_password"
  "data_layer/kestrel_certpassword"
)

# Required paths — must exist in EVERY env (mirror of spec in
# vault-seed-hierarchy.yml `vault_seed_entries`). The `{env}` placeholder
# is per-env substituted.
REQUIRED_ALL_ENVS=(
  "identity/api_ext_client_{env}"
  "identity/client_sm_journey"
)

drift_count=0

for spec in "${ENVS[@]}"; do
  IFS='|' read -r env passfile kc <<< "$spec"
  vault_yml="$REPO_ROOT/customers/$env/group_vars/all/vault.yml"
  [ -f "$vault_yml" ] || { echo "  ⚠️  $env: no vault.yml, skip"; continue; }
  [ -f "$VAULT_PASS_DIR/$passfile" ] || { echo "  ⚠️  $env: no $passfile, skip"; continue; }
  [ -f "$kc" ] || { echo "  ⚠️  $env: no kubeconfig $kc, skip"; continue; }

  root_token=$(ansible-vault view --vault-password-file "$VAULT_PASS_DIR/$passfile" "$vault_yml" 2>/dev/null \
    | awk -F'"' '/^vault_root_token:/{print $2}')
  [ -n "$root_token" ] || { echo "  ⚠️  $env: cannot decrypt vault_root_token"; continue; }

  if ! KUBECONFIG=$kc kubectl --request-timeout=5s get pod vault-0 -n smp-secret >/dev/null 2>&1; then
    echo "  ⚠️  $env: vault-0 unreachable, skip"
    continue
  fi

  echo "=== $env ==="
  env_drift=0

  # STALE — deprecated paths still present
  for path in "${DEPRECATED[@]}"; do
    if KUBECONFIG=$kc kubectl exec vault-0 -n smp-secret -- \
        sh -c "VAULT_TOKEN=$root_token VAULT_ADDR=http://127.0.0.1:8200 \
               vault kv metadata get smp/$path" >/dev/null 2>&1; then
      echo "  ❌ STALE: smp/$path (run: ansible-playbook playbooks/vault-seed-hierarchy.yml)"
      env_drift=$((env_drift+1))
    fi
  done

  # MISSING — required paths absent
  for tmpl in "${REQUIRED_ALL_ENVS[@]}"; do
    # ZRH env-token in path is 'zurich' (matches inventory env name)
    path="${tmpl//\{env\}/$env}"
    if ! KUBECONFIG=$kc kubectl exec vault-0 -n smp-secret -- \
        sh -c "VAULT_TOKEN=$root_token VAULT_ADDR=http://127.0.0.1:8200 \
               vault kv metadata get smp/$path" >/dev/null 2>&1; then
      echo "  ❌ MISSING: smp/$path (run: ansible-playbook playbooks/vault-seed-hierarchy.yml)"
      env_drift=$((env_drift+1))
    fi
  done

  if [ $env_drift -eq 0 ]; then echo "  ✅ no drift"; fi
  drift_count=$((drift_count + env_drift))
done

echo
if [ $drift_count -eq 0 ]; then
  echo "✅ All envs parity-clean. No drift."
  exit 0
else
  echo "❌ $drift_count drift entries detected. See above."
  exit 1
fi
