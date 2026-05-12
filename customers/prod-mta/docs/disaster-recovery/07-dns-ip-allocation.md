# 07 — DNS + IP Allocation (aka.sm)

> SmartMessage'in tüm MTA outbound trafiği `aka.sm` domain'i altında yayınlanır.
> Her IP için A record + PTR (reverse) + DKIM/SPF/DMARC kurulması gerekir.
> Tam doküman: [../DNS-EMAIL-SETUP-GUIDE.md](../DNS-EMAIL-SETUP-GUIDE.md).

## IP allocation tam tablosu

### 212.2.200.0/24 — Birinci blok

Aktif (PROD MTA Doruk'a tahsis):

| IP aralığı | Toplam | Pool | Worker (dummy0) | Kullanım |
|------------|--------|------|-----------------|----------|
| 212.2.200.162-171 | 10 | (free / warmup) | kubw-01 | rezerv |
| 212.2.200.172-181 | 10 | (free / warmup) | kubw-02 | rezerv |
| 212.2.200.182-190 | 9 | (free / warmup) | kubw-03 | rezerv |
| 212.2.200.200 | 1 | warmup | kubw-03 | aktif source |
| 212.2.200.201-210 | 10 | warmup | kubw-04 | aktif source |
| 212.2.200.211-220 | 10 | warmup | kubw-05 | aktif source |
| 212.2.200.{1-161, 191-199, 221-254} | ~190 | — | YOK | IronPort + boş (geçiş sonrası SMPMTA'ya verilecek) |

> **Bugünkü "resmi" aktif source listesi:** `src-200-200..220` (21 IP) — bunlar
> Lua policy'de `warmup` pool'una static fallback'te eklenmiş.

### 212.2.203.0/24 — İkinci blok

| IP aralığı | Toplam | Worker (dummy0) | Kullanım |
|------------|--------|-----------------|----------|
| 212.2.203.146-158, 162-163 | 15 | kubw-01 | warmup (Dragonfly'da var) |
| 212.2.203.164-177 | 14 | kubw-02 | warmup |
| 212.2.203.178-190, 194 | 14 | kubw-03 | warmup |
| 212.2.203.195-208 | 14 | kubw-04 | warmup |
| 212.2.203.209-222 | 14 | kubw-05 | warmup |
| 212.2.203.{1-145, 159-161, 191-193, 223-254} | ~180 | YOK | IronPort + boş |

> **Resmi aktif source listesi:** `src-203-200..220` (21 IP).
> Faz 3'te (IronPort kapatıldıktan sonra) toplam 508 IP MTA'ya devredilecek.

### Per-worker özet

| Worker | ens224 GW IP | dummy0 IP sayısı | İlk-son aralık |
|--------|--------------|------------------|----------------|
| kubw-01 | 212.2.200.194 | 25 | 200.{162-171} + 203.{146-158, 162-163} |
| kubw-02 | 212.2.200.195 | 24 | 200.{172-181} + 203.{164-177} |
| kubw-03 | 212.2.200.196 | 24 | 200.{182-190, 200} + 203.{178-190, 194} |
| kubw-04 | 212.2.200.197 | 24 | 200.{201-210} + 203.{195-208} |
| kubw-05 | 212.2.200.198 | 24 | 200.{211-220} + 203.{209-222} |

**Toplam dummy0:** 121 IP. **Aktif source pool:** 42 IP (yukarıda `**` ile).

## DNS records

### 1. Platform-genel

| Tip | Host | Değer | Amaç |
|-----|------|-------|------|
| A | `mx.aka.sm` | `45.145.21.148` | Bounce mail receiving (MX target) |
| A | `i.aka.sm` | (LB/CDN IP) | Tracking link router |
| A | `cdn.aka.sm` | (LB/CDN IP) | Image hosting |
| MX | `b.aka.sm` | `10 mx.aka.sm` | Bounce subdomain |
| MX | `aka.sm` | `10 mx.aka.sm` | Domain MX (opsiyonel — bounce'lar genelde b.aka.sm'e gider) |

### 2. SPF

```
aka.sm         TXT  "v=spf1 include:spf.aka.sm -all"
spf.aka.sm     TXT  "v=spf1 ip4:212.2.200.0/24 ip4:212.2.203.0/24 -all"
b.aka.sm       TXT  "v=spf1 ip4:212.2.200.0/24 ip4:212.2.203.0/24 -all"
```

`-all` (hard fail) — DKIM imzası ile uyumlu, alıcı server'lar SPF fail eden
IP'leri direkt reddedebilir.

### 3. DKIM

```
default._domainkey.aka.sm       TXT  "v=DKIM1; k=rsa; p=<base64-public-key>"
default._domainkey.b.aka.sm     TXT  "v=DKIM1; k=rsa; p=<base64-public-key>"
```

Selector hep `default` (Lua policy hardcoded). Public key Dragonfly'da
`mta:dkim:aka.sm` JSON'unun `DnsRecord` field'ında — UI'dan kopyala-yapıştır.

### 4. DMARC

```
_dmarc.aka.sm     TXT  "v=DMARC1; p=quarantine; rua=mailto:dmarc@smartmessage.com; pct=100"
_dmarc.b.aka.sm   TXT  "v=DMARC1; p=reject; rua=mailto:dmarc@smartmessage.com"
```

`b.aka.sm` (bounce subdomain) hiç çıkış gönderim yapmaz, `p=reject` daha sıkı.
Ana domain warm-up sonrası `p=reject`'e taşınmalı.

### 5. EHLO hostname A kayıtları

**508 A record** — her IP için (faz 3'te tam, şu an sadece aktif 42 kayıtlı):

```
mta1.aka.sm     A    212.2.200.1
mta2.aka.sm     A    212.2.200.2
...
mta254.aka.sm   A    212.2.200.254
mta255.aka.sm   A    212.2.203.1          # mta(N+254) for 203 block
mta256.aka.sm   A    212.2.203.2
...
mta508.aka.sm   A    212.2.203.254
```

⚠️ **Mapping ÖZEL:** `mta1..254` = 212.2.200.{1..254}. `mta255..508` = 212.2.203.{1..254}.
Yani 212.2.203.1 → mta255 (1+254=255), 212.2.203.200 → mta454 (200+254=454).

> Lua policy `get_egress_source` formülü FARKLI:
> ```
> src-200-N → EHLO mtaN.aka.sm        # block 200 için aynen N
> src-203-N → EHLO mta(N+55).aka.sm   # block 203 için +55 offset
> ```
> Bu Lua formülü Dragonfly'da SAKLANAN `EhloDomain` ile uyumlu olduğu için
> şu an sorun yok. Ama **DNS 254 offset, Lua 55 offset** — mismatch! Operatör
> doğrulamalı: aktif source IP'lerinin EHLO'su DNS'te varsa.
>
> Mevcut Dragonfly'dan örnek: `src-200-200` → EHLO `mta200.aka.sm` → DNS A
> `mta200.aka.sm → 212.2.200.200` — OK.
> Ama `src-203-200` → EHLO `mta255.aka.sm` (Lua: 200+55) → DNS A `mta255.aka.sm`
> hangi IP'ye gidiyor? **254 offset olsaydı 212.2.203.1**, ama Lua bunu source
> address 212.2.203.200 ile gönderir. Yani `mta255.aka.sm` ya 212.2.203.1
> ya da 212.2.203.200 olmalı. **Operatör doğrulamalı.**

### 6. PTR records (reverse DNS) — ⚠️ PENDING

Network/DC ekibinden istenecek. Tüm 508 IP için:

```
212.2.200.1     PTR  mta1.aka.sm
...
212.2.200.254   PTR  mta254.aka.sm
212.2.203.1     PTR  mta255.aka.sm
...
212.2.203.254   PTR  mta508.aka.sm
```

**Mevcut durum:** IP'lerin çoğu hâlâ `mta{N}.smrtmsg.com` (eski IronPort) PTR'ı
taşıyor. Bu PTR `mta{N}.aka.sm` ile uyumsuz olduğu için major mail provider'lar
(Gmail/Outlook) DKIM geçse bile gönderimleri spam'e veya reject'e atıyor.

**Yapılması gereken:** Network ekibinden PTR'ları SMPMTA'ya tahsis edilen
IP'ler için (212.2.200.200-220, 212.2.203.146-222) `mta{N}.aka.sm` formatına
çevirmelerini iste. IronPort hâlâ aktif IP'lere dokunma.

## Müşteri domain entegrasyonu (örnek: mail.abank.com)

Müşterinin kendi domain'iyle gönderim için 5 DNS kaydı (müşteri DNS'inde):

```
mail.abank.com               MX     10 mx.aka.sm                   # bounce route
mail.abank.com               TXT    "v=spf1 include:spf.aka.sm -all"
default._domainkey.mail.abank.com  CNAME  default._domainkey.aka.sm    # DKIM CNAME
_dmarc.mail.abank.com        TXT    "v=DMARC1; p=quarantine; rua=mailto:dmarc@smartmessage.com"
# Tracking link CNAME (opsiyonel)
track.mail.abank.com         CNAME  i.aka.sm
```

Detay: `../DNS-EMAIL-SETUP-GUIDE.md`.

## VLAN + Gateway

| Bilgi | Değer |
|-------|-------|
| VLAN | 376 (public) |
| Subnet | 212.2.200.0/24, 212.2.203.0/24 |
| Gateway (212.2.200.x) | 212.2.200.193 |
| Gateway (212.2.203.x) | 212.2.203.193 (varsayım — doğrulanmalı) |
| Worker ens224 IP | 212.2.200.194-198 (sadece routing için, source olarak kullanılmaz) |

⚠️ `/etc/sysconfig/network-scripts/route-ens224` ya da NetworkManager profile'ı
ile policy route table 100 default gateway'i 212.2.200.193 set edilmiş olmalı
(per worker `mta-ips.sh` içinde de tekrar set ediliyor — idempotent).

## DNS doğrulama komutları

```bash
# A records
dig +short mta200.aka.sm                 # 212.2.200.200 dönmeli
dig +short mx.aka.sm                     # 45.145.21.148

# SPF
dig +short -t TXT aka.sm | grep spf1
dig +short -t TXT spf.aka.sm

# DKIM (Dragonfly'daki ile karşılaştır)
dig +short -t TXT default._domainkey.aka.sm

# DMARC
dig +short -t TXT _dmarc.aka.sm

# PTR (kritik!)
for ip in 212.2.200.200 212.2.203.200 212.2.200.220; do
  echo -n "$ip → "; dig +short -x $ip
done
# Beklenen: mta200.aka.sm, mta255.aka.sm (veya 254 offset varsa farklı), mta220.aka.sm
# Mevcut (yanlış): mta200.smrtmsg.com, vs.
```

## Bilinen sorunlar

1. **PTR update bekliyor.** Network ekibinden yapılacak; email deliverability'in
   en büyük blocker'ı.
2. **mta1-mta508 DNS A kayıtlarının çoğu eksik.** Şu an muhtemelen sadece aktif
   42 source için kayıt var. Faz 3'te (IronPort sonrası) hepsi gerekecek.
3. **EHLO offset mismatch (Lua vs DNS):** Lua `src-203-N → mta(N+55).aka.sm`,
   DNS doc'ta `212.2.203.N → mta(N+254).aka.sm`. Operatör doğrulamalı.
4. **DMARC `aka.sm` quarantine'da.** Reputation built-up tamamlandığında `reject`'e
   geçilmeli.
