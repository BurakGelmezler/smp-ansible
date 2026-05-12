# 05 — Lua Policy (`smpmta-policy` ConfigMap)

> kumomta'nın tüm runtime davranışı bu ConfigMap'teki `init.lua` ile belirlenir.
> Blocking, suppression, tenant routing, dynamic pool/source resolution, DKIM,
> egress shaping — hepsi burada. Helm chart `smp-mta` chart'tan render edilir;
> PROD'a özel customization eklendiyse mutlaka chart'a commit edilmeli.

## ConfigMap yapısı

```
smpmta-policy (ConfigMap, smp-mta namespace)
├── init.lua           # Ana kumomta policy (server, hooks, routing)
├── shaping.toml       # Per-destination shaping kuralları
└── tsa_init.lua       # TSA (Traffic Shaping Automation) policy
```

kumomta pod'una mount path: `/opt/kumomta/etc/policy/`.

## init.lua — Detaylı açıklama

### 1. Başlangıç + dependencies

```lua
local kumo = require 'kumo'
local redis = require 'redis'
local shaping = require 'policy-extras.shaping'
local log_hooks = require 'policy-extras.log_hooks'

local TSA_HOSTS = {
  'http://smpmta-tsa-0.smpmta-tsa-headless.smp-mta.svc.cluster.local:8008',
  'http://smpmta-tsa-1.smpmta-tsa-headless.smp-mta.svc.cluster.local:8008',
}

local shaper = shaping:setup_with_automation {
  extra_files = { '/opt/kumomta/etc/policy/shaping.toml' },
  publish = TSA_HOSTS,
  subscribe = TSA_HOSTS,
}
```

TSA pod'larına shaping kararlarını publish eder, gelen otomatik shaping
güncellemelerini subscribe eder.

### 2. Elastic log hook — DEVRE DIŞI

```lua
-- Elasticsearch log webhook.
-- Disabled by default — inline Lua implementation PROD'da fail ediyordu
-- (total_messages_transfail on hook-elastic, queue sürekli büyüyordu).
-- Ship /var/log/kumomta to Elasticsearch via Filebeat / Fluent Bit instead.
-- Re-enable: `.Values.mta.elasticHookEnabled=true` ANCAK hook fix edildikten sonra.
```

⚠️ KAPALI tut. Açılırsa Dragonfly'da `hook-elastic` queue dolar, MTA dispatch yavaşlar.

### 3. Node-local IP filter (kritik!)

```lua
-- /proc/net/fib_trie taraması ile bu worker'daki 212.2.x.x IP'lerini set'e topla
-- get_egress_pool bu set'i kullanır → diğer worker'lara assigned source'ları
-- skip eder, bind() EADDRNOTAVAIL hatalarını önler.
local local_ips = {}
do
  local f = io.open('/proc/net/fib_trie', 'r')
  if f then
    for line in f:lines() do
      local ip = line:match('|%-%- (%d+%.%d+%.%d+%.%d+)')
      if ip and ip:sub(1, 6) == '212.2.' then
        local_ips[ip] = true
      end
    end
    f:close()
  end
end
```

**Neden:** Bir kumomta pod'u tüm Lua policy'yi yüklediği için pool tanımında
"src-200-200..220" 21 source görür. Ama bu pod'un host'unda fiilen sadece
~24 IP konfigure edilmiş. Bind etmeye çalışırsa diğer 18 source için
`EADDRNOTAVAIL` alır. Bu filter, pool'dan local'de olmayanları çıkarır.

### 4. Redis (Dragonfly) connection helper

```lua
local function get_redis()
  local pass = os.getenv('REDIS_PASSWORD') or ''
  local url = 'redis://dragonfly.smp-mta.svc.cluster.local:6379'
  if pass ~= '' then
    url = 'redis://:' .. pass .. '@dragonfly.smp-mta.svc.cluster.local:6379'
  end
  return redis.open { node = url }
end
```

`REDIS_PASSWORD` env var DaemonSet pod spec'inde Secret'tan injektion.
Şu an: `cozavAwEjicDreeezH0D`.

### 5. `init` hook — listener başlangıcı

```lua
kumo.on('init', function()
  kumo.start_esmtp_listener {
    listen        = '0.0.0.0:25',
    hostname      = os.getenv('MTA_HOSTNAME') or 'mta.aka.sm',
    banner        = ' ESMTP',
    relay_hosts   = {
      '127.0.0.0/8', '10.0.0.0/8', '172.16.0.0/12', '192.168.0.0/16',
      '45.145.21.145/32',  -- Bulutistan egress (smartmessage app servers)
    },
  }
  kumo.start_http_listener {
    listen        = '0.0.0.0:8000',
    trusted_hosts = { '127.0.0.1', '::1', '127.0.0.0/8', '10.0.0.0/8', '172.16.0.0/12' },
  }
  kumo.define_spool { name = 'data', path = '/var/spool/kumomta/data' }
  kumo.define_spool { name = 'meta', path = '/var/spool/kumomta/meta' }
  kumo.configure_local_logs { log_dir = '/var/log/kumomta' }

  shaper.setup_publish()
end)
```

| Setting | Değer | Notu |
|---------|-------|------|
| SMTP port | 25 | hostNetwork pod, port host'ta açılır |
| HTTP API | 8000 | management console buradan metric/control alır |
| Relay hosts | localhost + private + Bulutistan public IP | SmartMessage app server'larından mail kabulü |
| Spool | `/var/spool/kumomta/{data,meta}` | smpmta-spool-pv mount |
| Log | `/var/log/kumomta/` | Filebeat / FluentBit topluyor |

### 6. From / Recipient blocking

```lua
-- Redis key: mta:blocked:from:<email>
kumo.on('smtp_server_mail_from', function(sender)
  local ok, r = pcall(get_redis)
  if ok then
    local blocked = r:query('GET', 'mta:blocked:from:' .. sender.email)
    if blocked then kumo.reject(550, 'sender address is blocked') end
  end
end)

-- Redis key: mta:blocked:recipient:<email>
kumo.on('smtp_server_rcpt_to', function(recipient)
  local ok, r = pcall(get_redis)
  if ok then
    local blocked = r:query('GET', 'mta:blocked:recipient:' .. recipient.email)
    if blocked then kumo.reject(550, 'recipient address is blocked') end
  end
end)
```

Mgmt console'dan block ekleme/silme bu Redis key'lerini günceller.

### 7. Message received — suppression, metadata, DKIM

```lua
kumo.on('smtp_server_message_received', function(msg)
  -- 1. Suppression list (SISMEMBER mta:suppression_list)
  local rcpt = msg:recipient().email
  if rcpt then
    local ok, r = pcall(get_redis)
    if ok then
      local suppressed = r:query('SISMEMBER', 'mta:suppression_list', rcpt:lower())
      if suppressed and suppressed ~= 0 then
        msg:set_meta('queue', 'null')      -- queue 'null' = atılır
        return
      end
    end
  end

  -- 2. Metadata extract (header → meta)
  local campaign = msg:get_first_named_header_value('X-Campaign')
  if campaign then msg:set_meta('campaign', campaign) end

  local tenant = msg:get_first_named_header_value('X-Tenant')
  if tenant then msg:set_meta('tenant', tenant) end

  msg:set_meta('bounce_domain', 'b.aka.sm')

  -- 3. DKIM sign (sender domain → aka.sm fallback)
  local sender_domain = msg:sender().domain
  local key_file = string.format('/opt/kumomta/dkim/%s/private.key', sender_domain)
  local f = io.open(key_file, 'r')
  if not f then
    key_file = '/opt/kumomta/dkim/aka.sm/private.key'
    f = io.open(key_file, 'r')
    sender_domain = 'aka.sm'
  end
  if f then
    f:close()
    msg:dkim_sign(kumo.dkim.rsa_sha256_signer {
      domain   = sender_domain,
      selector = 'default',
      headers  = { 'From', 'To', 'Subject', 'Date', 'Message-ID' },
      key      = key_file,
    })
  end
end)
```

**DKIM strategy:** Sender domain key dosyası `/opt/kumomta/dkim/<domain>/private.key`
varsa o ile imzalar. Yoksa `aka.sm` fallback'i. **Selector hep `default`.**

### 8. Queue config (tenant → pool routing)

```lua
kumo.on('get_queue_config', function(domain, tenant, campaign, routing_domain)
  -- Default pool = warmup (aka.sm gerçek source IP'leri, src-nodeip değil)
  local pool = 'warmup'
  local ok, r = pcall(get_redis)
  if ok then
    -- Reputation isolation (özel pool override)
    local isolated = r:query('GET', 'mta:isolated:domain:' .. (domain or ''))
    if isolated then
      return kumo.make_queue_config { egress_pool = isolated }
    end
    -- Tenant pool assignment
    if tenant and tenant ~= '' then
      local tp = r:query('GET', 'mta:account:pool:' .. tenant)
      if tp then pool = tp end
    else
      local dflt = r:query('GET', 'mta:account:pool:default')
      if dflt then pool = dflt end
    end
  end
  return kumo.make_queue_config { egress_pool = pool }
end)
```

**Precedence:**
1. `mta:isolated:domain:<recipient_domain>` (highest — sender reputation isolation)
2. `mta:account:pool:<X-Tenant>` (sender'ın tenant'ı)
3. `mta:account:pool:default` (header yoksa)
4. Hardcoded `warmup` (Redis erişimi de fail ise)

### 9. Egress path config (per-domain shaping + loadtest sink)

```lua
kumo.on('get_egress_path_config', function(domain, egress_source, site_name)
  -- Loadtest sink: *.loadtest.local → black hole (port 1, gerçek MX yok)
  if domain == 'loadtest.local' or string.sub(domain, -15) == '.loadtest.local' then
    return kumo.make_egress_path {
      mx_list                 = { '127.0.0.1' },
      smtp_port               = 1,
      enable_tls              = 'OpportunisticInsecure',
      connection_limit        = 200,
      max_message_rate        = '5000/s',
      max_deliveries_per_connection = 1000,
      max_connection_rate     = '500/s',
      consecutive_connection_failures_before_delay = 100000,
    }
  end

  -- Dynamic shaping from Redis (mta:shaping:<domain>)
  local ok, r = pcall(get_redis)
  if ok then
    local custom = r:query('GET', 'mta:shaping:' .. (domain or ''))
    if custom then
      local jok, rule = pcall(kumo.json_parse, custom)
      if jok and rule then
        local params = {}
        if rule.maxConnectionRate then params.max_connection_rate = rule.maxConnectionRate end
        if rule.connectionLimit then params.connection_limit = tonumber(rule.connectionLimit) end
        if rule.maxMessageRate then params.max_message_rate = rule.maxMessageRate end
        if rule.tlsPolicy then params.enable_tls = rule.tlsPolicy end
        if next(params) then return kumo.make_egress_path(params) end
      end
    end
  end

  -- TSA shaping fallback (shaping.toml + automation)
  return shaper.get_egress_path_config(domain, egress_source, site_name)
end)
```

**Loadtest:** `traffic-gen --domain-suffix loadtest.local` kullanırken
`gmail.com.loadtest.local` gibi domain'ler oluşur. Suffix match olduğu için
hepsi black hole'a gider — full pipeline (queue, scheduler, smtp client, shaping)
ölçülür ama paket dışarı çıkmaz.

### 10. Egress pool (dynamic from Redis + static fallback)

```lua
kumo.on('get_egress_pool', function(pool_name)
  local ok, r = pcall(get_redis)
  if ok then
    local custom = r:query('GET', 'mta:pools:' .. pool_name)
    if custom then
      local jok, pool = pcall(kumo.json_parse, custom)
      if jok and pool and pool.entries and #pool.entries > 0 then
        local entries = {}
        for _, e in ipairs(pool.entries) do
          local sname = e.sourceName or e.SourceName
          local block, num = (sname or ''):match('src%-(%d+)%-(%d+)')
          if block and num then
            local ip = '212.2.' .. block .. '.' .. num
            if local_ips[ip] then
              -- ⚠️ Local IP filter burada uygulanır
              table.insert(entries, { name = sname, weight = e.weight or e.Weight or 1 })
            end
          else
            -- IP-pattern olmayan source'ları (src-nodeip vb.) her zaman ekle
            table.insert(entries, { name = sname, weight = e.weight or e.Weight or 1 })
          end
        end
        return kumo.make_egress_pool { name = pool_name, entries = entries }
      end
    end
  end

  -- Static fallback pools (Redis fail veya pool tanımsız)
  local entries = {}
  if pool_name == 'test' then
    return kumo.make_egress_pool { name = 'test', entries = { { name = 'src-nodeip' } } }
  elseif pool_name == 'bulk' then
    for i = 1, 200 do table.insert(entries, { name = 'src-200-' .. i }) end
  elseif pool_name == 'bulk-2' then
    for i = 1, 200 do table.insert(entries, { name = 'src-203-' .. i }) end
  elseif pool_name == 'transactional' then
    for i = 201, 220 do table.insert(entries, { name = 'src-200-' .. i }) end
  elseif pool_name == 'vip' then
    for i = 221, 250 do table.insert(entries, { name = 'src-200-' .. i }) end
  elseif pool_name == 'warmup' then
    for i = 201, 220 do table.insert(entries, { name = 'src-203-' .. i }) end
  elseif pool_name == 'reserve' then
    for i = 251, 254 do table.insert(entries, { name = 'src-200-' .. i }) end
    for i = 221, 254 do table.insert(entries, { name = 'src-203-' .. i }) end
  end
  if #entries > 0 then
    return kumo.make_egress_pool { name = pool_name, entries = entries }
  end
end)
```

**Static pool tanımları (Redis devre dışı kalsa bile):**

| Pool | IP aralığı (212.2.X.Y) | Amaç |
|------|------------------------|------|
| `bulk` | 200.1-200 | Toplu kampanya |
| `bulk-2` | 203.1-200 | Toplu kampanya (2. blok) |
| `transactional` | 200.201-220 | Şifre, onay, bildirim |
| `vip` | 200.221-250 | Önemli müşteriler |
| `warmup` | 203.201-220 | Yeni IP warm-up |
| `reserve` | 200.251-254 + 203.221-254 | Yedek |
| `test` | src-nodeip (worker NAT IP) | Reputation kötü, sadece test |

⚠️ Şu an Dragonfly'da sadece **`warmup` pool tanımlı** ve **42 source** kayıtlı
(`src-200-200..220` + `src-203-200..220`). Static fallback'teki `bulk/transactional/vip/...`
**Dragonfly'a yazılmadığı için** sadece Lua fallback ile aktif olur.

### 11. Egress source (dynamic from Redis + static fallback)

```lua
kumo.on('get_egress_source', function(source_name)
  -- Dynamic source from Dragonfly
  local ok, r = pcall(get_redis)
  if ok then
    local custom = r:query('GET', 'mta:sources:' .. source_name)
    if custom then
      local jok, src = pcall(kumo.json_parse, custom)
      if jok and src and src.sourceAddress then
        return kumo.make_egress_source {
          name           = source_name,
          source_address = src.sourceAddress or src.SourceAddress,
          ehlo_domain    = src.ehloDomain or src.EhloDomain or 'mta.aka.sm',
        }
      end
    end
  end

  -- Static src-nodeip (worker IP)
  if source_name == 'src-nodeip' then
    return kumo.make_egress_source {
      name           = 'src-nodeip',
      source_address = os.getenv('NODE_IP') or '0.0.0.0',
      ehlo_domain    = os.getenv('MTA_HOSTNAME') or 'mta.aka.sm',
    }
  end

  -- Static IP-pattern parser
  local block, ip = source_name:match('src%-(%d+)%-(%d+)')
  if block and ip then
    block = tonumber(block); ip = tonumber(ip)
    if block == 200 then
      return kumo.make_egress_source {
        name           = source_name,
        source_address = '212.2.200.' .. ip,
        ehlo_domain    = 'mta' .. ip .. '.aka.sm',
      }
    elseif block == 203 then
      -- 212.2.203.200 → mta255.aka.sm, 212.2.203.220 → mta275.aka.sm
      return kumo.make_egress_source {
        name           = source_name,
        source_address = '212.2.203.' .. ip,
        ehlo_domain    = 'mta' .. (55 + ip) .. '.aka.sm',
      }
    end
  end
end)
```

**EHLO mapping (kritik):**

| Source | source_address | EHLO domain |
|--------|----------------|-------------|
| `src-200-N` (N=1..254) | `212.2.200.N` | `mtaN.aka.sm` |
| `src-203-N` (N=1..254) | `212.2.203.N` | `mta(N+55).aka.sm` |
| `src-nodeip` | `NODE_IP` env | `MTA_HOSTNAME` env (mta.aka.sm) |

DNS A records bu mapping'e göre kurulur (bak: [07-dns-ip-allocation.md](07-dns-ip-allocation.md)).

## shaping.toml — Per-destination defaults

```toml
["default"]
connection_limit       = 10
max_connection_rate    = "100/s"
max_deliveries_per_connection = 100
enable_tls             = "OpportunisticInsecure"

["gmail.com"]
max_connection_rate    = "200/s"
connection_limit       = 20
max_deliveries_per_connection = 250
enable_tls             = "Required"

["yahoo.com"]
max_connection_rate    = "100/s"
connection_limit       = 10
max_deliveries_per_connection = 100

["outlook.com"]
max_connection_rate    = "50/s"
connection_limit       = 5
max_deliveries_per_connection = 50
enable_tls             = "Required"

["hotmail.com"]
max_connection_rate    = "50/s"
connection_limit       = 5
max_deliveries_per_connection = 50
enable_tls             = "Required"

["elastic.log_hook"]
mx_rollup              = false
connection_limit       = 10
max_deliveries_per_connection = 10000
max_connection_rate    = "500/s"
```

⚠️ `elastic.log_hook` defansif şekilde tanımlanmış — hook açılırsa overload
olmasın diye. Hook KAPALI olduğu için bu blok şu an etkisiz.

## tsa_init.lua — Traffic Shaping Automation

```lua
local kumo = require 'kumo'
local tsa  = require 'tsa'

kumo.on('tsa_init', function()
  tsa.configure_tsa_db_path '/var/spool/kumomta/tsa.db'
  tsa.start_http_listener {
    listen = '0.0.0.0:8008',
    trusted_hosts = { '127.0.0.1', '::1', '10.0.0.0/8', '172.16.0.0/12' },
  }
end)

local cached_load_shaping_data = kumo.memoize(kumo.shaping.load, {
  name = 'tsa_load_shaping_data', ttl = '5 minutes', capacity = 4,
})

kumo.on('tsa_load_shaping_data', function()
  return cached_load_shaping_data {
    '/opt/kumomta/share/policy-extras/shaping.toml',
    '/opt/kumomta/etc/policy/shaping.toml',
  }
end)
```

TSA pod (smpmta-tsa StatefulSet, 2 replica):
- HTTP API: 8008 (kumomta pod'ları subscribe/publish için)
- Local sqlite DB: `/var/spool/kumomta/tsa.db`
- Shaping data 5 dakika cache

## Lua policy değiştirme

Chart üzerinden:
```bash
# 1. Lua dosyasını edit et (chart'ta veya values'ta tutuluyorsa)
vim smp-helm/smp-mta/templates/configmap-policy.yaml
# (veya values override etmek mümkünse customers/prod-mta/values/smp-mta.yaml)

# 2. Helm upgrade
helm upgrade smp-mta ./smp-mta -n smp-mta \
  -f smp-mta/values.yaml -f customers/prod-mta/values/smp-mta.yaml

# 3. kumomta pod'larında policy reload
# kumomta SIGHUP ile reload eder, ama hostNetwork DaemonSet'te direkt
# delete pod ile rolling restart en güvenli:
kubectl -n smp-mta rollout restart daemonset/smpmta

# 4. Doğrulama
kubectl -n smp-mta logs daemonset/smpmta --tail=50 | grep -i "init\|loaded"
```

⚠️ **Hot reload süresince queue'da bekleyen mail'ler etkilenmez.** Yeni gelenler
yeni policy ile işlenir.
