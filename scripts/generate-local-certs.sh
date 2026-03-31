#!/usr/bin/env bash
# =============================================================================
# Generate Local Development Certificates from Vault PKI
# =============================================================================
# Developer'lar bu scripti calistirarak local cert'lerini yeniler.
# Cert'ler certs/ altina yazilir.
#
# Gereksinimler:
#   - vault CLI (brew install vault)
#   - jq (brew install jq)
#   - openssl (macOS varsayilan)
#   - Dev Vault'a network erisimi (VPN)
#
# Kullanim:
#   ./generate-local-certs.sh                     # Default: certs/
#   ./generate-local-certs.sh /path/to/output      # Ozel output dizini
#   VAULT_ADDR=http://... ./generate-local-certs.sh  # Farkli Vault
# =============================================================================

set -euo pipefail

# ---------------------
# Configuration
# ---------------------
OUTPUT_DIR="${1:-certs}"
VAULT_ADDR="${VAULT_ADDR:-http://10.111.46.61:30820}"
PKI_MOUNT="pki_int"
KESTREL_ROLE="kestrel-app"
KESTREL_CN="kestrel.sandbox.smp"
KESTREL_SANS="kestrel,localhost,kestrel.smp.svc,kestrel.smp.svc.cluster.local,*.smp-api.svc.cluster.local,*.smp-worker.svc.cluster.local"
CERT_TTL="2160h"  # 90 days
PFX_PASSWORD="mvoK1e8klh34t9biSfDp"

# ---------------------
# Pre-checks
# ---------------------
for cmd in vault jq openssl; do
    if ! command -v "$cmd" &>/dev/null; then
        echo "ERROR: $cmd not found. Install with: brew install $cmd"
        exit 1
    fi
done

export VAULT_ADDR

# Check Vault connectivity
if ! vault status &>/dev/null; then
    echo "ERROR: Vault unreachable at $VAULT_ADDR"
    echo "Ensure VPN is connected and VAULT_ADDR is correct."
    exit 1
fi

# Check if logged in
if ! vault token lookup &>/dev/null; then
    echo "Vault token not set. Logging in..."
    echo "Run: vault login <token>"
    echo "Dev token: hvs.gDRgs2QE5W9n24lV6LKMSpzB"
    exit 1
fi

# Create output directory
mkdir -p "$OUTPUT_DIR"

echo "=== Generating Local Dev Certificates ==="
echo "Vault: $VAULT_ADDR"
echo "Output: $OUTPUT_DIR"
echo ""

# ---------------------
# 1. Download CA Chain
# ---------------------
echo "📥 Downloading CA certificate chain..."
vault read -field=certificate "${PKI_MOUNT}/cert/ca_chain" > "${OUTPUT_DIR}/ca.crt" 2>/dev/null || \
    curl -s -H "X-Vault-Token: $(vault print token)" "${VAULT_ADDR}/v1/${PKI_MOUNT}/cert/ca_chain" > "${OUTPUT_DIR}/ca.crt"

echo "   ✅ CA cert: ${OUTPUT_DIR}/ca.crt"

# ---------------------
# 2. Issue Kestrel Certificate
# ---------------------
echo "🔐 Issuing Kestrel certificate (role: ${KESTREL_ROLE})..."

ISSUE_RESPONSE=$(vault write -format=json "${PKI_MOUNT}/issue/${KESTREL_ROLE}" \
    common_name="${KESTREL_CN}" \
    alt_names="${KESTREL_SANS}" \
    ttl="${CERT_TTL}" \
    format=pem 2>&1)

if [ $? -ne 0 ]; then
    echo "ERROR: Certificate issuance failed:"
    echo "$ISSUE_RESPONSE"
    exit 1
fi

# Extract cert, key, issuing_ca
echo "$ISSUE_RESPONSE" | jq -r '.data.certificate' > "${OUTPUT_DIR}/kestrel.crt"
echo "$ISSUE_RESPONSE" | jq -r '.data.private_key' > "${OUTPUT_DIR}/kestrel.key"
echo "$ISSUE_RESPONSE" | jq -r '.data.issuing_ca' >> "${OUTPUT_DIR}/kestrel.crt"  # Append CA to chain

# Generate PFX
openssl pkcs12 -export \
    -out "${OUTPUT_DIR}/${KESTREL_CN}.pfx" \
    -inkey "${OUTPUT_DIR}/kestrel.key" \
    -in "${OUTPUT_DIR}/kestrel.crt" \
    -certfile "${OUTPUT_DIR}/ca.crt" \
    -passout "pass:${PFX_PASSWORD}" 2>/dev/null

# Also create compatibility symlink
cp "${OUTPUT_DIR}/ca.crt" "${OUTPUT_DIR}/rbtmq-ca.crt"

# Cleanup temp files
rm -f "${OUTPUT_DIR}/kestrel.crt" "${OUTPUT_DIR}/kestrel.key"

echo "   ✅ Kestrel PFX: ${OUTPUT_DIR}/${KESTREL_CN}.pfx"
echo "   ✅ RabbitMQ CA: ${OUTPUT_DIR}/rbtmq-ca.crt"

# ---------------------
# 3. Certificate Info
# ---------------------
echo ""
echo "📋 Certificate Details:"
openssl pkcs12 -in "${OUTPUT_DIR}/${KESTREL_CN}.pfx" -passin "pass:${PFX_PASSWORD}" -nokeys -info 2>/dev/null | \
    openssl x509 -noout -subject -dates -issuer 2>/dev/null || true

echo ""
echo "=== Done ==="
echo ""
echo "Add these to your appsettings.Development.json:"
echo '  "SmartMessage": {'
echo '    "CertificateProvider": {'
echo '      "Enabled": true,'
echo '      "Source": "VaultPki",'
echo '      "VaultPki": { "CacheDirectory": "certs/" },'
echo '      "FileFallback": {'
echo "        \"CertDirectory\": \"${OUTPUT_DIR}\","
echo "        \"CaCertPath\": \"${OUTPUT_DIR}/ca.crt\""
echo '      }'
echo '    }'
echo '  }'
echo ""
echo "Or set VAULT_ADDR and VAULT_TOKEN for dynamic issuance at startup."
