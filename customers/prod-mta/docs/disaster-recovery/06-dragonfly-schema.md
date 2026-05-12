# 06 — Dragonfly (Redis) Schema

> Dragonfly: kumomta state'i + management console runtime state'i.
> Tüm key'ler `mta:` prefix'iyle, namespace-style.

## Bağlantı

| Bilgi | Değer |
|-------|-------|
| Service (cluster içi) | `dragonfly.smp-mta.svc.cluster.local:6379` |
| Service (NodePort) | `10.111.73.71:31379` |
| Password | `cozavAwEjicDreeezH0D` |
| Persistence | hostPath `/data/dragonfly-persistent` on `prd-x-kubw-02` (local PV, 20Gi) |
| Snapshot | Dragonfly otomatik snapshot (default config) |

Bağlantı (debug):
```bash
kubectl -n smp-mta exec -it deploy/dragonfly -- \
  redis-cli -a cozavAwEjicDreeezH0D
```

## Live key inventory (2026-05-11)

| Prefix | Count | Type | Açıklama |
|--------|-------|------|----------|
| `mta:sources:src-{block}-{N}` | 121 | string (JSON) | Her IP için source tanımı |
| `mta:source_list` | 1 | string (JSON array) | Tüm source isimlerinin listesi (UI için) |
| `mta:pools:{name}` | 1 (warmup) | string (JSON) | Pool tanımı + entries[] |
| `mta:pool_list` | 1 | string (JSON array) | Tüm pool isimleri (UI için) |
| `mta:dkim:{domain}` | 1 (aka.sm) | string (JSON) | DKIM public key + selector + metadata |
| `mta:dkim:{domain}:privkey` | 1 | string | DKIM private key (PEM body) |
| `mta:dkim_list` | 1 | string (JSON array) | Domain'lerin listesi |
| `mta:account:pool:default` | 1 | string | Default tenant pool (current: `warmup`) |
| `mta:account:pool:{tenant}` | 0+ | string | Tenant-spesifik pool override |
| `mta:warmup:volume:warmup:{YYYY-MM-DD}` | 11 | string (int) | Günlük gönderim volume sayacı (warmup tracking) |
| `mta:suppression:stats` | 1 | hash/string | Suppression list metrics |
| `mta:suppression_list` | 1 | SET (Redis SET) | Suppress edilen email adresleri (lowercase) |

## Key pattern detayları

### Sources — `mta:sources:src-{block}-{N}`

Value (JSON string):
```json
{
  "Name": "src-200-200",
  "SourceAddress": "212.2.200.200",
  "EhloDomain": "mta200.aka.sm"
}
```

Naming convention:
- `src-200-N` (N=1..254) → 212.2.200.N + EHLO `mtaN.aka.sm`
- `src-203-N` (N=1..254) → 212.2.203.N + EHLO `mta(N+55).aka.sm`

Lua policy bunu önce dener (`mta:sources:<name>`); yoksa static formula'ya düşer.

### Source list — `mta:source_list`

Value (JSON array):
```json
["src-200-162","src-200-163",...,"src-203-222"]
```

Mgmt console UI bu listeyi okuyarak tablo doldurur. Lua bunu kullanmaz (her source
ayrı GET ile çekilir).

### Pools — `mta:pools:{name}`

Value (JSON):
```json
{
  "name": "warmup",
  "entries": [
    { "sourceName": "src-200-162", "weight": 1 },
    { "sourceName": "src-200-163", "weight": 1 },
    ...
  ]
}
```

Lua policy `get_egress_pool(name)` bunu GET ile alır, JSON parse eder, local IP
filter uygular (`local_ips[ip]`), sadece bu worker'da var olan IP'leri pool'a
ekler.

### Pool list — `mta:pool_list`

Value (JSON array):
```json
["warmup"]
```

Şu an yalnızca `warmup` pool tanımlı. Diğer pool'lar (bulk, transactional, vip,
reserve) Dragonfly'da yok — Lua static fallback ile dolduruluyor.

### Default tenant pool — `mta:account:pool:default`

Value (string): `warmup`

Mail'de `X-Tenant` header yoksa bu pool kullanılır. Hardcoded Lua fallback de
`warmup` (Dragonfly fail'inde de güvenli).

### Tenant-specific pool — `mta:account:pool:{tenant}`

Value (string): pool name

Örnek:
```
SET mta:account:pool:acme-corp transactional
```
→ `X-Tenant: acme-corp` header'lı mail'ler `transactional` pool'una gider.

### DKIM keys — `mta:dkim:{domain}` + `mta:dkim:{domain}:privkey`

`mta:dkim:aka.sm` value (JSON, public metadata):
```json
{
  "Domain": "aka.sm",
  "Selector": "default",
  "PublicKey": "MIIBCgKCAQEAtiRXcZbRdKit...",
  "DnsRecord": "v=DKIM1; k=rsa; p=MIIBCgKCAQEAtiRXcZbRdKit...",
  "CreatedAt": "2026-05-11T13:17:51Z",
  "RotatedAt": null
}
```

`mta:dkim:aka.sm:privkey` value (string): RSA private key body (PEM without headers
or with — chart implementation'a göre değişir).

⚠️ Lua policy DKIM private key'leri **dosya sistemden** (`/opt/kumomta/dkim/<domain>/private.key`)
okur, Dragonfly'dan değil. Dragonfly'daki kopya mgmt console'un UI'ında göstermek
ve DNS record render etmek için. **İki kaynak senkron olmalı.**

### Suppression list — `mta:suppression_list`

Type: Redis SET

```bash
SADD mta:suppression_list bounced@example.com
SISMEMBER mta:suppression_list user@example.com    # 0 veya 1
```

Lua policy `smtp_server_message_received` hook'unda `SISMEMBER` ile sorgular.
Match olursa `msg:set_meta('queue', 'null')` → message silent drop.

### Suppression stats — `mta:suppression:stats`

Counters (mgmt console için).

### Blocking (yoksa create edilir)

| Key | Açıklama |
|-----|----------|
| `mta:blocked:from:<email>` | Sender block — varsa GET truthy döner, Lua `kumo.reject(550, ...)` |
| `mta:blocked:recipient:<email>` | Recipient block — same |

### Reputation isolation — `mta:isolated:domain:<recipient_domain>`

Value: pool name (örn. `vip`)

```bash
SET mta:isolated:domain:gmail.com vip
```
→ Gmail'e gönderilen tüm mail VIP pool'undan (regardless of tenant).

Lua `get_queue_config` ilk olarak bunu kontrol eder, varsa tenant pool'unu
override eder.

### Dynamic shaping — `mta:shaping:<domain>`

Value (JSON):
```json
{
  "maxConnectionRate": "200/s",
  "connectionLimit": 20,
  "maxMessageRate": "1000/s",
  "tlsPolicy": "Required"
}
```

Lua `get_egress_path_config` bunu önce dener (loadtest hariç). Yoksa
shaping.toml + TSA automation kullanır.

### Warmup volume tracking — `mta:warmup:volume:{pool}:{YYYY-MM-DD}`

Value (string, int): O günkü gönderim sayısı.

```bash
GET mta:warmup:volume:warmup:2026-04-16      # "14"
```

Mgmt console warmup progress chart'ı bunu kullanır.

## Tam recreate (boş cluster'a seed)

42 source + 1 pool + default tenant + DKIM aka.sm seed:

```bash
# 1. Her source için (örnek 21 IP, src-200-200..220)
for i in $(seq 200 220); do
  redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:sources:src-200-$i" \
    "{\"Name\":\"src-200-$i\",\"SourceAddress\":\"212.2.200.$i\",\"EhloDomain\":\"mta$i.aka.sm\"}"
done

# 2. 212.2.203.x bloku için (21 IP, EHLO = mta(N+55).aka.sm)
for i in $(seq 200 220); do
  EHLO=$((i+55))
  redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:sources:src-203-$i" \
    "{\"Name\":\"src-203-$i\",\"SourceAddress\":\"212.2.203.$i\",\"EhloDomain\":\"mta$EHLO.aka.sm\"}"
done

# 3. Source list (mgmt UI için)
SRC_JSON=$(
  for i in $(seq 200 220); do echo "\"src-200-$i\""; done
  for i in $(seq 200 220); do echo "\"src-203-$i\""; done
  | jq -sc .
)
redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:source_list" "$SRC_JSON"

# 4. Warmup pool (tüm 42 source ile)
POOL_JSON=$(
  echo "{\"name\":\"warmup\",\"entries\":["
  first=true
  for i in $(seq 200 220); do
    [ "$first" = true ] && first=false || echo ","
    echo "{\"sourceName\":\"src-200-$i\",\"weight\":1}"
  done
  for i in $(seq 200 220); do
    echo ",{\"sourceName\":\"src-203-$i\",\"weight\":1}"
  done
  echo "]}"
)
redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:pools:warmup" "$POOL_JSON"

# 5. Pool list
redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:pool_list" '["warmup"]'

# 6. Default tenant → warmup
redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:account:pool:default" "warmup"

# 7. DKIM aka.sm
# (Önce openssl ile keypair oluştur, public key'i base64 ye çevir,
# JSON metadata'yı doldur)
DKIM_JSON='{"Domain":"aka.sm","Selector":"default","PublicKey":"...","DnsRecord":"v=DKIM1; k=rsa; p=...","CreatedAt":"2026-05-11T00:00:00Z","RotatedAt":null}'
redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:dkim:aka.sm" "$DKIM_JSON"
redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:dkim:aka.sm:privkey" "$(cat aka.sm.private.pem)"
redis-cli -h dragonfly -a cozavAwEjicDreeezH0D SET "mta:dkim_list" '["aka.sm"]'
```

> ⚠️ Mgmt console API'si bu seed işlemini yapan endpoint'lere sahip olmalı —
> doğrudan Redis manipülasyonu yerine API kullan: `POST /api/sources/bulk-create`,
> `POST /api/pools`, `POST /api/dkim/generate`. Detayı `smp.mta.management-repo`'da.

## Veri yedekleme

Dragonfly Save (RDB-uyumlu):
```bash
kubectl -n smp-mta exec deploy/dragonfly -- \
  redis-cli -a cozavAwEjicDreeezH0D BGSAVE

# Snapshot dosyası: /data/dump.rdb (hostPath /data/dragonfly-persistent içinde)
```

PV backup (kubw-02 host'unda):
```bash
ssh root@prd-x-kubw-02 'tar czf /tmp/dragonfly-$(date +%F).tgz /data/dragonfly-persistent'
scp prd-x-kubw-02:/tmp/dragonfly-*.tgz <off-cluster-storage>/
```

Restore:
```bash
# 1. Dragonfly pod'u durdur
kubectl -n smp-mta scale deploy/dragonfly --replicas=0

# 2. Snapshot'ı yerine yaz
ssh root@prd-x-kubw-02 'tar xzf /tmp/dragonfly-YYYY-MM-DD.tgz -C /'

# 3. Pod'u başlat
kubectl -n smp-mta scale deploy/dragonfly --replicas=1
```

## Mgmt console'dan yazılan key'ler

`smp.mta.management-repo` (.NET API) Redis'e şu key'leri yazar:

| API endpoint | Key |
|--------------|-----|
| `POST /api/sources` | `mta:sources:{name}` + `mta:source_list` |
| `POST /api/pools` | `mta:pools:{name}` + `mta:pool_list` |
| `POST /api/dkim` | `mta:dkim:{domain}` + `mta:dkim:{domain}:privkey` + `mta:dkim_list` |
| `POST /api/suppression/add` | `SADD mta:suppression_list <email>` |
| `POST /api/blocks/from` | `mta:blocked:from:{email}` |
| `POST /api/blocks/recipient` | `mta:blocked:recipient:{email}` |
| `POST /api/tenants/{tenant}/pool` | `mta:account:pool:{tenant}` |
| `POST /api/shaping/{domain}` | `mta:shaping:{domain}` |
| `POST /api/isolation/{domain}` | `mta:isolated:domain:{domain}` |

⚠️ Lua policy ve mgmt console **aynı schema**'ya bağlı. Lua'da yeni key eklerseniz
mgmt console'a da CRUD endpoint'i ekleyin. Aksi halde UI'dan görünmez ya da
gelişigüzel düşer.
