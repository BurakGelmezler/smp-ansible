#!/usr/bin/env bash
# =============================================================================
# Vault PKI Engine Setup Script
# =============================================================================
# Two-tier CA: Root CA (Dev Vault) -> Intermediate CA per environment
#
# Usage:
#   Phase 1 - Root CA + Dev Intermediate (run on Dev Vault):
#     ./vault-pki-setup.sh root-ca
#     ./vault-pki-setup.sh intermediate --env sandbox
#
#   Phase 2 - UAT/PROD Intermediate (run on each Vault):
#     ./vault-pki-setup.sh intermediate-csr --env uat
#     # Transfer CSR to Dev, sign, transfer back:
#     ./vault-pki-setup.sh sign-intermediate --csr /tmp/uat-int.csr --env uat
#     # On UAT Vault:
#     ./vault-pki-setup.sh import-intermediate --cert /tmp/uat-int.crt
#
#   Phase 3 - PKI Roles (run on each Vault):
#     ./vault-pki-setup.sh roles --env sandbox
#
#   Phase 4 - AppRole Auth (run on each Vault):
#     ./vault-pki-setup.sh approle
#
#   All-in-one for Dev (Root + Intermediate + Roles + AppRole):
#     ./vault-pki-setup.sh all --env sandbox
# =============================================================================

set -euo pipefail

# ---------------------
# Configuration
# ---------------------
ROOT_PKI_PATH="pki"
INT_PKI_PATH="pki_int"
ROOT_TTL="219000h"       # ~25 years
INT_TTL="43800h"         # ~5 years
ROOT_KEY_BITS=4096
INT_KEY_BITS=4096
CERT_KEY_BITS=2048

# Default namespaces for SAN generation
K8S_NAMESPACES="smp"
CLUSTER_DOMAIN="cluster.local"

# IP SANs per environment (POSIX-compatible, no associative arrays)
IP_SANS_sandbox="10.111.46.141,10.111.46.142,10.111.46.143,10.111.46.120,10.111.46.121,10.111.46.61,10.111.46.62,10.111.46.63,10.111.46.131,10.111.46.132,10.111.46.133,127.0.0.1"
IP_SANS_prod="10.51.165.163,10.51.165.164,10.51.165.165,10.51.165.166,10.51.165.161,10.51.165.162,10.51.165.89,127.0.0.1"

# ---------------------
# Functions
# ---------------------

check_vault() {
    if ! command -v vault &>/dev/null; then
        echo "ERROR: vault CLI not found in PATH"
        exit 1
    fi
    if [ -z "${VAULT_ADDR:-}" ]; then
        echo "ERROR: VAULT_ADDR not set"
        exit 1
    fi
    vault status >/dev/null 2>&1 || {
        echo "ERROR: Vault is sealed or unreachable at $VAULT_ADDR"
        exit 1
    }
    echo "Vault OK: $VAULT_ADDR"
}

setup_root_ca() {
    echo "=== Setting up Root CA ==="

    # Enable Root PKI
    vault secrets enable -path="${ROOT_PKI_PATH}" pki 2>/dev/null || echo "Root PKI already enabled"
    vault secrets tune -max-lease-ttl="${ROOT_TTL}" "${ROOT_PKI_PATH}"

    # Generate Root CA
    vault write "${ROOT_PKI_PATH}/root/generate/internal" \
        common_name="SmartMessage Internal Root CA" \
        organization="SmartMessage" \
        ou="Infrastructure" \
        country="TR" \
        province="Istanbul" \
        ttl="${ROOT_TTL}" \
        key_type=rsa \
        key_bits="${ROOT_KEY_BITS}" \
        issuer_name="smp-root-ca"

    # Configure URLs
    vault write "${ROOT_PKI_PATH}/config/urls" \
        issuing_certificates="${VAULT_ADDR}/v1/${ROOT_PKI_PATH}/ca" \
        crl_distribution_points="${VAULT_ADDR}/v1/${ROOT_PKI_PATH}/crl"

    # Export Root CA cert
    vault read -field=certificate "${ROOT_PKI_PATH}/cert/ca" > /tmp/smp-root-ca.crt
    echo "Root CA certificate exported to /tmp/smp-root-ca.crt"
    echo "IMPORTANT: Distribute this file to ALL environments and VMs"
}

setup_intermediate() {
    local env="${1:?ENV required (sandbox|prod)}"
    local env_label
    case "${env}" in
        sandbox) env_label="Sandbox" ;;
        prod)    env_label="Production" ;;
        *)       echo "ERROR: Unknown env: ${env}"; exit 1 ;;
    esac

    echo "=== Setting up ${env_label} Intermediate CA ==="

    # Enable Intermediate PKI
    vault secrets enable -path="${INT_PKI_PATH}" pki 2>/dev/null || echo "Intermediate PKI already enabled"
    vault secrets tune -max-lease-ttl="${INT_TTL}" "${INT_PKI_PATH}"

    # Generate CSR
    vault write -format=json "${INT_PKI_PATH}/intermediate/generate/internal" \
        common_name="SmartMessage ${env_label} Intermediate CA" \
        organization="SmartMessage" \
        ou="Infrastructure" \
        country="TR" \
        province="Istanbul" \
        key_type=rsa \
        key_bits="${INT_KEY_BITS}" \
        | jq -r '.data.csr' > "/tmp/${env}-int.csr"

    echo "Intermediate CSR generated: /tmp/${env}-int.csr"

    # If Root CA is on this same Vault, sign immediately
    if vault secrets list -format=json | jq -e ".\"${ROOT_PKI_PATH}/\"" >/dev/null 2>&1; then
        echo "Root CA detected on this Vault - signing intermediate..."
        sign_intermediate "/tmp/${env}-int.csr" "${env}"
        import_intermediate "/tmp/${env}-int.crt"
    else
        echo "Root CA NOT on this Vault."
        echo "Transfer /tmp/${env}-int.csr to the Root CA Vault and run:"
        echo "  ./vault-pki-setup.sh sign-intermediate --csr /tmp/${env}-int.csr --env ${env}"
        echo "Then transfer the signed cert back and run:"
        echo "  ./vault-pki-setup.sh import-intermediate --cert /tmp/${env}-int.crt"
    fi
}

sign_intermediate() {
    local csr_file="${1:?CSR file required}"
    local env="${2:?ENV required}"

    echo "=== Signing Intermediate CSR ==="
    vault write -format=json "${ROOT_PKI_PATH}/root/sign-intermediate" \
        csr=@"${csr_file}" \
        format=pem_bundle \
        ttl="${INT_TTL}" \
        | jq -r '.data.certificate' > "/tmp/${env}-int.crt"

    echo "Signed intermediate cert: /tmp/${env}-int.crt"
}

import_intermediate() {
    local cert_file="${1:?Cert file required}"

    echo "=== Importing Signed Intermediate Certificate ==="
    vault write "${INT_PKI_PATH}/intermediate/set-signed" \
        certificate=@"${cert_file}"

    # Configure URLs
    vault write "${INT_PKI_PATH}/config/urls" \
        issuing_certificates="${VAULT_ADDR}/v1/${INT_PKI_PATH}/ca" \
        crl_distribution_points="${VAULT_ADDR}/v1/${INT_PKI_PATH}/crl"

    echo "Intermediate CA imported and configured"
}

setup_roles() {
    local env="${1:?ENV required (sandbox|prod)}"

    echo "=== Creating PKI Roles for ${env} ==="

    local base_domains="smp,${K8S_NAMESPACES}.svc,${K8S_NAMESPACES}.svc.${CLUSTER_DOMAIN},${env}.smp,localhost"
    local cluster_svc_names="postgresql,mongo,rabbit,redis,dragonfly,seaweedfs,etcd"
    local cluster_svc_env_names="postgresql.${env}.smp,mongo.${env}.smp,rabbit.${env}.smp,redis.${env}.smp,dragonfly.${env}.smp,seaweedfs.${env}.smp"
    local server_svc_names="elasticsearch,identity,kestrel,smtp,oracle,mssql,nginx"
    local server_svc_env_names="elasticsearch.${env}.smp,identity.${env}.smp,kestrel.${env}.smp,smtp.${env}.smp,oracle.${env}.smp,mssql.${env}.smp,nginx.${env}.smp"

    # Role: data-cluster-svr-cli (PG, Mongo, RMQ, Redis, Dragonfly, SeaweedFS, etcd)
    # serverAuth + clientAuth + IP SANs
    echo "Creating role: data-cluster-svr-cli"
    vault write "${INT_PKI_PATH}/roles/data-cluster-svr-cli" \
        allowed_domains="${base_domains},${cluster_svc_names},${cluster_svc_env_names}" \
        allow_subdomains=true \
        allow_glob_domains=true \
        allow_bare_domains=true \
        allow_localhost=true \
        allow_ip_sans=true \
        server_flag=true \
        client_flag=true \
        key_type=rsa \
        key_bits="${CERT_KEY_BITS}" \
        max_ttl=8760h \
        ttl=2160h \
        organization="SmartMessage" \
        ou="Data Layer"

    # Role: data-server-only (Elasticsearch server)
    echo "Creating role: data-server-only"
    vault write "${INT_PKI_PATH}/roles/data-server-only" \
        allowed_domains="${base_domains},${server_svc_names},${server_svc_env_names}" \
        allow_subdomains=true \
        allow_glob_domains=true \
        allow_bare_domains=true \
        allow_localhost=true \
        allow_ip_sans=false \
        server_flag=true \
        client_flag=false \
        key_type=rsa \
        key_bits="${CERT_KEY_BITS}" \
        max_ttl=8760h \
        ttl=2160h \
        organization="SmartMessage" \
        ou="Data Layer"

    # Role: data-client-only (Elasticsearch client)
    echo "Creating role: data-client-only"
    vault write "${INT_PKI_PATH}/roles/data-client-only" \
        allowed_domains="${base_domains},elasticsearch-client,elasticsearch-client.${env}.smp" \
        allow_subdomains=true \
        allow_bare_domains=true \
        allow_localhost=false \
        allow_ip_sans=false \
        server_flag=false \
        client_flag=true \
        key_type=rsa \
        key_bits="${CERT_KEY_BITS}" \
        max_ttl=8760h \
        ttl=2160h \
        organization="SmartMessage" \
        ou="Data Layer"

    # Role: kestrel-app (.NET Kestrel apps in K8s)
    echo "Creating role: kestrel-app"
    vault write "${INT_PKI_PATH}/roles/kestrel-app" \
        allowed_domains="smp-api.svc.${CLUSTER_DOMAIN},smp-worker.svc.${CLUSTER_DOMAIN},${K8S_NAMESPACES}.svc.${CLUSTER_DOMAIN},${env}.smp,localhost,kestrel,kestrel.${env}.smp" \
        allow_subdomains=true \
        allow_glob_domains=true \
        allow_bare_domains=true \
        allow_localhost=true \
        allow_ip_sans=false \
        server_flag=true \
        client_flag=false \
        key_type=rsa \
        key_bits="${CERT_KEY_BITS}" \
        max_ttl=2160h \
        ttl=720h \
        organization="SmartMessage" \
        ou="Application Layer"

    # Role: ingress-tls (Ingress Nginx + API Gateway Nginx frontend wildcard)
    echo "Creating role: ingress-tls"
    vault write "${INT_PKI_PATH}/roles/ingress-tls" \
        allowed_domains="smartmessage.com,smp.local,aka.sm,${env}.smp" \
        allow_subdomains=true \
        allow_glob_domains=true \
        allow_bare_domains=true \
        allow_localhost=false \
        allow_ip_sans=false \
        server_flag=true \
        client_flag=false \
        key_type=rsa \
        key_bits="${CERT_KEY_BITS}" \
        max_ttl=8760h \
        ttl=2160h \
        organization="SmartMessage" \
        ou="Ingress"

    echo "All PKI roles created"
}

setup_approle() {
    echo "=== Setting up AppRole Auth ==="

    # Enable AppRole
    vault auth enable approle 2>/dev/null || echo "AppRole already enabled"

    # Policy for PKI issuance
    vault policy write pki-issue - <<'POLICY'
# Issue certificates from intermediate CA
path "pki_int/issue/*" {
  capabilities = ["create", "update"]
}

# Sign CSRs via intermediate CA
path "pki_int/sign/*" {
  capabilities = ["create", "update"]
}

# Read Root CA cert
path "pki/cert/ca" {
  capabilities = ["read"]
}

# Read Intermediate CA cert and chain
path "pki_int/cert/ca" {
  capabilities = ["read"]
}
path "pki_int/cert/ca_chain" {
  capabilities = ["read"]
}

# List available roles
path "pki_int/roles" {
  capabilities = ["list"]
}
POLICY

    # AppRole for Ansible
    echo "Creating AppRole: ansible-pki"
    vault write auth/approle/role/ansible-pki \
        token_policies="pki-issue" \
        token_ttl=1h \
        token_max_ttl=4h \
        secret_id_ttl=0 \
        token_num_uses=0

    local ansible_role_id
    ansible_role_id=$(vault read -field=role_id auth/approle/role/ansible-pki/role-id)
    local ansible_secret_id
    ansible_secret_id=$(vault write -field=secret_id -f auth/approle/role/ansible-pki/secret-id)

    echo ""
    echo "=== Ansible AppRole Credentials ==="
    echo "Role ID:   ${ansible_role_id}"
    echo "Secret ID: ${ansible_secret_id}"
    echo ""

    # AppRole for cert-manager
    echo "Creating AppRole: cert-manager-pki"
    vault write auth/approle/role/cert-manager-pki \
        token_policies="pki-issue" \
        token_ttl=1h \
        token_max_ttl=4h \
        secret_id_ttl=0 \
        token_num_uses=0

    local cm_role_id
    cm_role_id=$(vault read -field=role_id auth/approle/role/cert-manager-pki/role-id)
    local cm_secret_id
    cm_secret_id=$(vault write -field=secret_id -f auth/approle/role/cert-manager-pki/secret-id)

    echo "=== cert-manager AppRole Credentials ==="
    echo "Role ID:   ${cm_role_id}"
    echo "Secret ID: ${cm_secret_id}"
    echo ""
    echo "IMPORTANT: Save these credentials securely!"
    echo "  Ansible: Store in vault or ansible-vault encrypted vars"
    echo "  cert-manager: Create K8s secret:"
    echo "    kubectl create secret generic vault-approle-cert-manager \\"
    echo "      -n cert-manager --from-literal=secret-id=${cm_secret_id}"
}

# ---------------------
# Main
# ---------------------

ACTION="${1:-help}"
ENV=""
CSR_FILE=""
CERT_FILE=""

shift || true
while [[ $# -gt 0 ]]; do
    case "$1" in
        --env)  ENV="$2"; shift 2 ;;
        --csr)  CSR_FILE="$2"; shift 2 ;;
        --cert) CERT_FILE="$2"; shift 2 ;;
        *)      echo "Unknown option: $1"; exit 1 ;;
    esac
done

check_vault

case "${ACTION}" in
    root-ca)
        setup_root_ca
        ;;
    intermediate)
        setup_intermediate "${ENV:?--env required}"
        ;;
    intermediate-csr)
        setup_intermediate "${ENV:?--env required}"
        ;;
    sign-intermediate)
        sign_intermediate "${CSR_FILE:?--csr required}" "${ENV:?--env required}"
        ;;
    import-intermediate)
        import_intermediate "${CERT_FILE:?--cert required}"
        ;;
    roles)
        setup_roles "${ENV:?--env required}"
        ;;
    approle)
        setup_approle
        ;;
    all)
        setup_root_ca
        setup_intermediate "${ENV:?--env required}"
        setup_roles "${ENV}"
        setup_approle
        ;;
    help|*)
        echo "Usage: $0 <action> [options]"
        echo ""
        echo "Actions:"
        echo "  root-ca              Create Root CA on this Vault"
        echo "  intermediate         Create Intermediate CA (signs if Root CA is local)"
        echo "  intermediate-csr     Generate Intermediate CSR only"
        echo "  sign-intermediate    Sign an Intermediate CSR with Root CA"
        echo "  import-intermediate  Import signed Intermediate cert"
        echo "  roles                Create PKI roles"
        echo "  approle              Setup AppRole auth for Ansible and cert-manager"
        echo "  all                  Run all steps (Root + Intermediate + Roles + AppRole)"
        echo ""
        echo "Options:"
        echo "  --env sandbox|prod   Certificate environment"
        echo "  --csr <file>         CSR file path (for sign-intermediate)"
        echo "  --cert <file>        Signed cert file path (for import-intermediate)"
        echo ""
        echo "Examples:"
        echo "  # Dev Vault - full setup:"
        echo "  export VAULT_ADDR=http://10.111.46.61:30820"
        echo "  vault login hvs.gDRgs2QE5W9n24lV6LKMSpzB"
        echo "  $0 all --env sandbox"
        echo ""
        echo "  # UAT Vault - generate CSR, sign on Dev, import:"
        echo "  export VAULT_ADDR=http://10.111.46.131:30820"
        echo "  vault login hvs.59hN3RnNOK2W4rpPxye7aFZT"
        echo "  $0 intermediate-csr --env sandbox"
        echo "  # Transfer CSR to Dev Vault, sign, transfer back"
        echo "  $0 import-intermediate --cert /tmp/sandbox-int.crt"
        echo "  $0 roles --env sandbox"
        echo "  $0 approle"
        ;;
esac
