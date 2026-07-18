#!/usr/bin/env bash
# =============================================================================
# Migros — Prerequisite / Erişim Preflight Kontrolü
# =============================================================================
# AMAÇ: Prerequisite dokümanındaki erişimlerin (FW/port/DNS/Vault) gerçekten
#       açık olup olmadığını smp-sre pod'undan tek komutla kontrol eder.
#       Eksik (❌) satırlar = güvenlik/ağ ekibinden talep edilecek erişimler.
#
# ÇALIŞTIRMA (kubectl erişimi olan host'tan):
#   SRE=$(kubectl get pods -n smp-sre --no-headers | grep '^sre' | awk '{print $1}' | head -1)
#   kubectl exec -i -n smp-sre $SRE -c sre -- bash < mig-preflight.sh
#
# Çıktı: her erişim için ✅/❌ + sonda EKSİK listesi. Hiç ❌ yoksa "TÜM ERİŞİMLER OK".
# Not: nginx (Azure-TBD) ve AWS-KMS egress bu pod'dan tam doğrulanamaz → INFO satırı.
# =============================================================================
set -u
PASS=0; FAIL=0; declare -a MISS=()

tcp(){ # label host port
  if python3 -c "import socket,sys; s=socket.socket(); s.settimeout(4); rc=s.connect_ex(('$2',$3)); s.close(); sys.exit(0 if rc==0 else 1)" 2>/dev/null; then
    printf "  ✅ %-26s %s:%s\n" "$1" "$2" "$3"; PASS=$((PASS+1))
  else
    printf "  ❌ %-26s %s:%s\n" "$1" "$2" "$3"; FAIL=$((FAIL+1)); MISS+=("$1  ($2:$3)")
  fi
}

echo "############ MIGROS PREFLIGHT — $(date -u +%Y-%m-%dT%H:%MZ) ############"

echo; echo "== DATA-LAYER (smp-sre → müşteri VM) =="
tcp "Oracle scan-listener" dbosmartmessage01.migros.local 1521
for ip in 10.34.85.31 10.34.85.32 10.34.85.33; do tcp "Oracle node" "$ip" 1521; done
for ip in 10.34.9.203 10.34.9.204 10.34.9.205; do tcp "Redis" "$ip" 6379; tcp "Redis-sentinel" "$ip" 26379; done
for ip in 10.34.9.200 10.34.9.201 10.34.9.202; do tcp "RabbitMQ amqp" "$ip" 5672; done
tcp "Rabbit mgmt" 10.34.9.200 15672
for ip in 10.34.9.206 10.34.9.207 10.34.9.208; do tcp "MongoDB" "$ip" 27017; done

echo; echo "== IZLEME PORTLARI (AKS -> data-layer exporter'lari) =="
# NEDEN AYRI BOLUM: uygulama portlari acilip IZLEME portlari unutuluyor. Migros'ta
# aynen bu oldu — 15672 (mgmt) ACIK ama 15692 (prometheus) KAPALI, ayni host.
# Exporter'lar VM'de calisir (localhost/metrics = 200) ama Prometheus erisemez →
# Grafana data-layer dashboard'lari KALICI BOS kalir. Bkz. MIG-MUSTERI-AKSIYONLARI H0.
for ip in 10.34.9.200 10.34.9.201 10.34.9.202 10.34.9.203 10.34.9.204 10.34.9.205 \
          10.34.9.206 10.34.9.207 10.34.9.208; do tcp "node_exporter" "$ip" 9100; done
for ip in 10.34.9.206 10.34.9.207 10.34.9.208; do tcp "mongodb_exporter" "$ip" 9216; done
for ip in 10.34.9.203 10.34.9.204 10.34.9.205; do tcp "redis_exporter" "$ip" 9121; done
for ip in 10.34.9.200 10.34.9.201 10.34.9.202; do tcp "rabbitmq_prometheus" "$ip" 15692; done

echo; echo "== CLUSTER / VAULT / INGRESS (in-cluster) =="
tcp "AKS ingress LB :80"  10.33.45.11 80
tcp "AKS ingress LB :443" 10.33.45.11 443
for w in 10.33.45.7 10.33.45.9 10.33.45.10 10.33.45.12; do tcp "Vault NodePort" "$w" 30820; done

echo; echo "== DNS (smp-*.migrosduyuru.com — CoreDNS/gerçek DNS) =="
for h in smp-api smp-app smp-r smp-cdn; do
  ip=$(getent hosts "$h.migrosduyuru.com" 2>/dev/null | awk '{print $1}' | head -1)
  if [ -n "$ip" ]; then printf "  ✅ %-26s → %s\n" "$h.migrosduyuru.com" "$ip"; PASS=$((PASS+1))
  else printf "  ❌ %-26s RESOLVE YOK\n" "$h.migrosduyuru.com"; FAIL=$((FAIL+1)); MISS+=("DNS $h.migrosduyuru.com"); fi
done

echo; echo "== Vault sağlık (NodePort 30820 /sys/health) =="
VH=$(curl -s -m5 http://10.33.45.7:30820/v1/sys/health 2>/dev/null)
if [ -n "$VH" ]; then
  SEAL=$(echo "$VH" | python3 -c "import json,sys;print(json.load(sys.stdin).get('sealed'))" 2>/dev/null)
  [ "$SEAL" = "False" ] && { echo "  ✅ Vault erişilebilir + UNSEALED"; PASS=$((PASS+1)); } \
                        || { echo "  ❌ Vault SEALED (sealed=$SEAL) — unseal gerek"; FAIL=$((FAIL+1)); MISS+=("Vault unseal"); }
else echo "  ❌ Vault 30820 yanıt yok"; FAIL=$((FAIL+1)); MISS+=("Vault 30820 erişim"); fi

echo; echo "== ingress üzerinden uygulama sağlığı (login/identity) =="
IC=$(curl -s -m6 -o /dev/null -w '%{http_code}' -H 'Host: smp-api.migrosduyuru.com' http://10.33.45.11/identity/.well-known/openid-configuration 2>/dev/null)
[ "$IC" = "200" ] && { echo "  ✅ identity discovery 200 (uygulama ayakta)"; PASS=$((PASS+1)); } \
                  || { echo "  ❌ identity discovery HTTP=$IC"; FAIL=$((FAIL+1)); MISS+=("identity discovery (ingress)"); }

echo; echo "== VM OUTBOUND — ghcr/paket egress (ZORUNLU — Seçenek B: VM'ler ghcr'a çıkmalı) =="
# KARAR (2026-06-30): air-gap KALDIRILACAK — data-layer + nginx VM'leri ghcr'a egress
#   almalı (RPM/paket direkt pull; pod-stage workaround'a gerek kalmasın).
#   KAPALI ise ❌ = ağ/güvenlik ekibinden TALEP edilecek erişim.
#   Gerekli hedefler: ghcr.io:443 (registry) + pkg-containers.githubusercontent.com:443 (blob/layer)
# Çalıştır: SSH_PASS='<ca_svc_ansible pw>' kubectl exec -i -n smp-sre <sre> -c sre -- env SSH_PASS="$SSH_PASS" bash < mig-preflight.sh
GHCR_HOSTS="ghcr.io pkg-containers.githubusercontent.com"
if [ -n "${SSH_PASS:-}" ] && command -v sshpass >/dev/null 2>&1; then
  # DIKKAT: swfs (.119) + spark (.120) DAHIL — 2026-07-18'de tam bu ikisinde ghcr
  # egress KAPALI cikti (curl 28) ve node_exporter kurulamadi. Liste eksik oldugu
  # icin aylarca fark edilmemisti; her data-layer VM'i tek tek test edilmeli.
  for hp in redis:10.34.9.203 rabbit:10.34.9.200 mongo:10.34.9.206 swfs:10.34.9.119 spark:10.34.9.120; do
    lbl=${hp%%:*}; ip=${hp##*:}
    for gh in $GHCR_HOSTS; do
      code=$(sshpass -p "$SSH_PASS" ssh -n -o StrictHostKeyChecking=no -o ConnectTimeout=6 "ca_svc_ansible@$ip" \
             "curl -s -m6 -o /dev/null -w '%{http_code}' https://$gh/v2/ 2>/dev/null" 2>/dev/null)
      if [ -n "$code" ] && [ "$code" != "000" ]; then
        printf "  ✅ %-20s %-38s AÇIK (HTTP %s)\n" "$lbl ($ip)" "$gh" "$code"; PASS=$((PASS+1))
      else
        printf "  ❌ %-20s %-38s KAPALI — TALEP ET\n" "$lbl ($ip)" "$gh"; FAIL=$((FAIL+1)); MISS+=("ghcr egress: $lbl ($ip) -> $gh:443")
      fi
    done
  done
  echo "  ℹ️  nginx VM'leri (Azure-TBD) kurulunca aynı ghcr egress burada kontrol edilecek."
else
  echo "  ⚠️  SSH_PASS verilmedi → VM ghcr egress testi ATLANDI (Seçenek B için zorunlu)."
  FAIL=$((FAIL+1)); MISS+=("VM ghcr egress testi ATLANDI — SSH_PASS ver, tekrar çalıştır")
fi

echo; echo "== EGRESS SSL-INSPECTION — Slack log kanalı (advisory, MIG-MUSTERI-AKSIYONLARI G1) =="
# hooks.slack.com'a giden outbound TLS FortiGate deep-inspection'a takılıyorsa sunulan
# sertifika Migros iç CA'sı (Fortinet) ile imzalı olur → SMP Slack log kanalı PartialChain
# verir (işlevsel etki YOK, sadece Slack bildirimi + log gürültüsü). Bu bir go-live blocker
# DEĞİL → PASS/FAIL sayacına dahil edilmez, yalnızca advisory.
if command -v openssl >/dev/null 2>&1; then
  ISS=$(echo | timeout 10 openssl s_client -connect hooks.slack.com:443 -servername hooks.slack.com 2>/dev/null | openssl x509 -noout -issuer 2>/dev/null)
  if echo "$ISS" | grep -qiE 'fortinet|migros'; then
    echo "  ⚠️  hooks.slack.com SSL-inspection INTERCEPT → Slack log kanalı PartialChain."
    echo "      issuer: ${ISS#issuer=}"
    echo "      Aksiyon (G1): FortiGate exempt'e ekle VEYA Slack log kanalını kapat (Kibana/Grafana zaten mevcut)."
  elif [ -n "$ISS" ]; then
    echo "  ✅ hooks.slack.com zinciri temiz (${ISS#issuer=}) — Slack log kanalı çalışır."
  else
    echo "  ℹ️  hooks.slack.com bu pod'dan doğrulanamadı — cluster egress'te ayrıca kontrol edilecek."
  fi
else
  echo "  ℹ️  openssl yok → Slack SSL-inspection kontrolü atlandı."
fi

echo; echo "== CONFIG ↔ SERVIS TUTARLILIĞI (sarkan hedef taraması) =="
# NEDEN: SMP config'leri (values-postgre-prod.yaml gibi ORTAK base'ler) bazı
# bileşenlerin VARLIĞINI VARSAYAR — spamd, KEDA, HAProxy, MTA dragonfly... Ama o
# bileşenin gerçekten kurulması customers/<env>/smp-delivery/ altına ArgoCD
# Application'ı eklemeye bağlıdır. İki taraf arasında hiçbir doğrulama yoktur.
# Sonuç: config bir servisi işaret eder, karşılığı yoktur, ÜRÜN PATLAMAZ
# (abortOnConnectFail=false / sidecar fallback kaldırılmış) — özellik sessizce ölür.
#
# 2026-07-18'de bu tarama migros'ta 3 sarkan hedefi TEK SEFERDE buldu:
#   spamd.smp-content-safety  → spam skorlama ölüydü (3 API onu çağırıyordu)
#   dragonfly.smp-mta         → MTA'sı olmayan ortamlara miras kalan ölü config
#   smp-smpp-api.smp-api      → smpp bilinçli kapalı (zararsız)
# Aynı sınıf: HAProxy / KEDA / spamd / data-layer exporter'ları hiç kurulmamıştı.
#
# NOT: "YOK" her zaman hata değildir — bilinçli kapatılmış bileşenler de çıkar.
# Amaç sessizliği kırmak: her sarkan hedef GÖZDEN GEÇİRİLMELİ.
if command -v kubectl >/dev/null 2>&1; then
  kubectl get svc -A --no-headers 2>/dev/null | awk '{print $2"."$1}' | sort -u > /tmp/_svcs.txt
  for ns in smp-api smp-worker smp-router smp-ui; do
    kubectl -n "$ns" get cm -o json 2>/dev/null
  done > /tmp/_cms.json
  python3 - <<'PYEOF'
import re, os
try:
    raw = open('/tmp/_cms.json').read()
    have = {l.strip() for l in open('/tmp/_svcs.txt') if l.strip()}
except Exception as e:
    print(f"  ℹ️  tarama atlandı ({e})"); raise SystemExit
hosts = sorted(set(re.findall(r'([a-z0-9][a-z0-9.\-]*?)\.svc\.cluster\.local', raw)))
dangling = []
for h in hosts:
    parts = h.split('.')
    key = '.'.join(parts[-2:]) if len(parts) >= 2 else h   # <service>.<namespace>
    if key not in have:
        dangling.append(h)
print(f"  taranan cluster-içi hedef: {len(hosts)}   sarkan: {len(dangling)}")
for h in dangling:
    print(f"  ⚠️  SARKAN → {h}  (config işaret ediyor, Service YOK)")
if not dangling:
    print("  ✅ config'lerdeki tüm cluster-içi hedeflerin Service karşılığı var")
open('/tmp/_dangling.txt','w').write("\n".join(dangling))
PYEOF
  if [ -s /tmp/_dangling.txt ]; then
    while read -r d; do [ -n "$d" ] && MISS+=("sarkan config hedefi: $d (bileşen kurulu mu? gözden geçir)"); done < /tmp/_dangling.txt
  fi
  rm -f /tmp/_svcs.txt /tmp/_cms.json /tmp/_dangling.txt
else
  echo "  ℹ️  kubectl yok → config↔servis taraması atlandı."
fi

echo; echo "== INFO (bu pod'dan doğrulanamaz — ayrı kontrol) =="
echo "  ℹ️  nginx API Gateway → Azure'a taşınıyor (TBD). nginx→ingress(80/443) + nginx→Vault(30820) + inbound(80/443/25/465/587) Azure NSG'de kontrol edilecek."
echo "  ℹ️  AWS KMS egress (Vault auto-unseal) → cluster egress/NSG'de kontrol edilecek (BEKLEMEDE)."

echo; echo "############ ÖZET ############"
echo "  PASS=$PASS   FAIL=$FAIL"
if [ "${#MISS[@]}" -gt 0 ]; then
  echo "  ❌ EKSİK / TALEP EDİLECEK ERİŞİMLER:"
  for m in "${MISS[@]}"; do echo "     - $m"; done
else
  echo "  ✅ TÜM KONTROL EDİLEN ERİŞİMLER OK"
fi
