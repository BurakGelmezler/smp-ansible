#!/usr/bin/env bash
# =============================================================================
# Migros APGW (nginx) wildcard TLS cert → Vault  (smp/certificates/apgw_tls)
# =============================================================================
# Wildcard *.migrosduyuru.com cert'i GELDİĞİNDE çalıştır. kubectl erişimi olan
# host'tan koşar (Mac + /tmp/migros.kubeconfig ya da herhangi bir kubectl host).
#   - Token OTOMATİK: vault-init secret'ten root token çekilir (elle paste YOK).
#   - Vault'a yazma kubectl exec ile (in-cluster) → VM/NodePort/network GEREKMEZ.
#   - nginx'teki vault-agent (30820 açıkken) ~30s'de çeker + reload (zero-downtime).
#     vault-agent henüz yoksa: cert'i ayrıca VM'e elle kopyala (/etc/nginx/ssl).
#
# Kullanım:
#   CERT=wildcard.crt KEY=wildcard.key [CHAIN=chain.crt] bash upload-apgw-cert.sh
# =============================================================================
set -euo pipefail

: "${KUBECONFIG:=/tmp/migros.kubeconfig}"
export KUBECONFIG
NS="${VAULT_NS:-smp-secret}"
CERT="${CERT:?CERT=<wildcard.crt> gerekli (tam zincir önerilir)}"
KEY="${KEY:?KEY=<wildcard.key> gerekli}"
CHAIN="${CHAIN:-$CERT}"

for f in "$CERT" "$KEY" "$CHAIN"; do
  [ -r "$f" ] || { echo "HATA: okunamadı: $f" >&2; exit 1; }
done

echo ">> root token (vault-init secret)"
ROOT=$(kubectl get secret vault-init -n "$NS" -o go-template='{{index .data "init.json"}}' \
        | base64 -d | python3 -c "import json,sys;print(json.load(sys.stdin)['root_token'])")
[ -n "$ROOT" ] || { echo "HATA: root token alınamadı" >&2; exit 1; }

echo ">> unsealed vault pod aranıyor"
POD=""
for p in vault-0 vault-1 vault-2; do
  if kubectl exec -n "$NS" "$p" -- sh -c 'VAULT_ADDR=http://127.0.0.1:8200 vault status -format=json' 2>/dev/null | grep -q '"sealed": *false'; then
    POD="$p"; break
  fi
done
[ -n "$POD" ] || { echo "HATA: unsealed vault pod yok" >&2; exit 1; }
echo "   pod=$POD"

C=$(base64 < "$CERT" | tr -d '\n')
K=$(base64 < "$KEY"  | tr -d '\n')
CH=$(base64 < "$CHAIN" | tr -d '\n')

echo ">> vault kv put smp/certificates/apgw_tls"
kubectl exec -i -n "$NS" "$POD" -- sh -c "export VAULT_ADDR=http://127.0.0.1:8200 VAULT_TOKEN='$ROOT'
vault kv put smp/certificates/apgw_tls \
  certificate=\"\$(echo '$C' | base64 -d)\" \
  private_key=\"\$(echo '$K' | base64 -d)\" \
  ca_chain=\"\$(echo '$CH' | base64 -d)\""

echo ">> doğrulama (subject + tarih):"
kubectl exec -n "$NS" "$POD" -- sh -c "VAULT_ADDR=http://127.0.0.1:8200 VAULT_TOKEN='$ROOT' vault kv get -field=certificate smp/certificates/apgw_tls" \
  | openssl x509 -noout -subject -dates 2>/dev/null || true

echo ">> TAMAM. 30820 + vault-agent varsa nginx ~30s'de yeni cert'le reload eder."
echo "   (vault-agent yoksa: cert'i /etc/nginx/ssl/migros.{crt,key}'e elle kopyalayıp 'nginx -s reload')"
