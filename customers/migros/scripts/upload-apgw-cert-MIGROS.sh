#!/usr/bin/env bash
# =============================================================================
# Migros API Gateway (nginx) wildcard TLS cert → SmartMessage Vault
# =============================================================================
# *** MIGROS TARAFINDAN çalıştırılır *** (SmartMessage AKS/kubectl GEREKMEZ).
#
# Önkoşullar:
#   - Bu host'tan SmartMessage Vault NodePort'una erişim: TCP 30820
#     (FW: <bu host> → AKS worker 10.33.45.0/24 : 30820)
#   - curl + python3 (RHEL/Linux'ta standart)
#   - SmartMessage'in verdiği:  VAULT_ADDR  +  VAULT_TOKEN  (apgw-cert-write, scoped)
#   - Wildcard cert dosyaları:  *.migrosduyuru.com  (tam zincir önerilir)
#
# Kullanım:
#   export VAULT_ADDR="http://10.33.45.7:30820"          # SmartMessage iletir (worker IP)
#   export VAULT_TOKEN="hvs.XXXXXXXX..."                 # SmartMessage iletir (scoped token)
#   CERT=wildcard.migrosduyuru.com.crt \
#   KEY=wildcard.migrosduyuru.com.key \
#   CHAIN=chain.crt \
#     bash upload-apgw-cert-MIGROS.sh
#
# Sonuç: cert SmartMessage Vault'a yazılır; nginx (vault-agent) ~30s'de alır + reload
#        eder (zero-downtime). Cert yenilendiğinde tekrar çalıştırın.
# =============================================================================
set -euo pipefail

VAULT_ADDR="${VAULT_ADDR:?VAULT_ADDR gerekli (SmartMessage iletir, ör. http://10.33.45.7:30820)}"
VAULT_TOKEN="${VAULT_TOKEN:?VAULT_TOKEN gerekli (SmartMessage apgw-cert-write token)}"
CERT="${CERT:?CERT=<wildcard.migrosduyuru.com.crt> gerekli (tam zincir: leaf+intermediate)}"
KEY="${KEY:?KEY=<wildcard.migrosduyuru.com.key> gerekli}"
CHAIN="${CHAIN:-$CERT}"

for f in "$CERT" "$KEY" "$CHAIN"; do
  [ -r "$f" ] || { echo "HATA: dosya okunamadı: $f" >&2; exit 1; }
done

# PEM içeriğini JSON'a güvenli göm (çok satırlı → escape)
TMP="$(mktemp)"
python3 - "$CERT" "$KEY" "$CHAIN" > "$TMP" <<'PY'
import json, sys
c, k, ch = [open(a, encoding="utf-8").read() for a in sys.argv[1:4]]
print(json.dumps({"data": {"certificate": c, "private_key": k, "ca_chain": ch}}))
PY

echo ">> Yazılıyor: $VAULT_ADDR/v1/smp/data/certificates/apgw_tls"
HTTP="$(curl -s -o /tmp/apgw-resp.json -w '%{http_code}' -X POST \
  -H "X-Vault-Token: $VAULT_TOKEN" \
  --data @"$TMP" \
  "$VAULT_ADDR/v1/smp/data/certificates/apgw_tls")"
rm -f "$TMP"

if [ "$HTTP" = "200" ]; then
  echo ">> BAŞARILI (HTTP 200). nginx ~30sn içinde yeni sertifikayı alıp reload edecek (kesintisiz)."
  rm -f /tmp/apgw-resp.json
else
  echo ">> HATA (HTTP $HTTP):" >&2
  cat /tmp/apgw-resp.json >&2 2>/dev/null || true
  rm -f /tmp/apgw-resp.json
  exit 1
fi
