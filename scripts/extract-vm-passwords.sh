#!/usr/bin/env bash
# =============================================================================
# Extract VM root + thor passwords from <ENV>-VM-INVENTORY.md  →  YAML snippet
# =============================================================================
# Output paste-able under `vault_vm_passwords:` in
# customers/<env>/group_vars/all/vault.yml (ansible-vault encrypted).
#
# Usage:
#   scripts/extract-vm-passwords.sh dev       > /tmp/vm-pw-dev.yaml
#   scripts/extract-vm-passwords.sh uat       > /tmp/vm-pw-uat.yaml
#   scripts/extract-vm-passwords.sh zrh       > /tmp/vm-pw-zrh.yaml
#   scripts/extract-vm-passwords.sh prod      > /tmp/vm-pw-prod.yaml
#   scripts/extract-vm-passwords.sh prod-mta  > /tmp/vm-pw-prod-mta.yaml
#
# Then:
#   ansible-vault edit customers/<env>/group_vars/all/vault.yml
#     # paste the snippet under `vault_vm_passwords:`
#
# Re-run after rotation/new-host: regenerate snippet, re-edit vault.yml.
# =============================================================================

set -euo pipefail

ENV=${1:?usage: $0 <dev|uat|zrh|prod|prod-mta>}

case "$ENV" in
  dev)      DOC="../../docs/infrastructure/access/DEV-VM-INVENTORY-v1.0.md";   HOST_PREFIX="dev-x-"; CUSTOMER_DIR="dev" ;;
  uat)      DOC="customers/uat/docs/UAT-VM-INVENTORY-v1.0.md";                  HOST_PREFIX="uat-x-"; CUSTOMER_DIR="uat" ;;
  zrh)      DOC="customers/legacy-prod/docs/ZRH-VM-INVENTORY-v2.0.md";          HOST_PREFIX="zrh-y-"; CUSTOMER_DIR="legacy-prod" ;;
  prod)     DOC="customers/prod/docs/PROD-VM-INVENTORY.md";                     HOST_PREFIX="prd-y-"; CUSTOMER_DIR="prod" ;;
  prod-mta) DOC="customers/prod-mta/docs/PROD-MTA-VM-INVENTORY.md";             HOST_PREFIX="prd-x-"; CUSTOMER_DIR="prod-mta" ;;
  *)        echo "unknown env: $ENV (use dev|uat|zrh|prod|prod-mta)" >&2; exit 2 ;;
esac

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
DOC_PATH="$REPO_ROOT/$DOC"

[ -f "$DOC_PATH" ] || { echo "doc not found: $DOC_PATH" >&2; exit 1; }

echo "# Auto-generated from $DOC ($(date -u +%Y-%m-%dT%H:%M:%SZ))"
echo "# Paste under \`vault_vm_passwords:\` in customers/$CUSTOMER_DIR/group_vars/all/vault.yml"
echo "vault_vm_passwords:"
# Match rows whose column 2 (after first `|`) contains the lowercase hostname.
# Doc table layout varies: column 1 may be UPPERCASE hostname or some other ID;
# column 2 is always the canonical lowercase hostname.
awk -F'|' -v prefix="${HOST_PREFIX}" '
  /^\|/ {
    host=$3; gsub(/[ \t]/,"",host);
    if (host !~ "^"prefix"[a-z]+-[0-9]+$") next;
    npfx=NF-2; tpfx=NF-1;
    rp=$npfx; tp=$tpfx;
    gsub(/[ `]/,"",rp); gsub(/[ `]/,"",tp);
    if (rp == "" || rp ~ /^\(/) next;
    printf "  %s:\n", host;
    printf "    root: %s\n", rp;
    if (tp != "" && substr(tp,1,1) != "(") {
      printf "    thor: %s\n", tp;
    }
  }
' "$DOC_PATH"
