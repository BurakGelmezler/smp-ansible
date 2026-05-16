# 01 — VM Network (ens192 + ens224 + dummy0 + policy routing)

> Her worker iki NIC + bir dummy interface taşır. Cluster trafiği `ens192`'den,
> SMTP outbound `ens224`'ten gider. Outbound IP havuzu `dummy0` üzerinde + policy
> route table 100 ile gateway 212.2.200.193'e yönlendirilir.

## NIC topolojisi

| NIC | Amaç | Subnet | Worker örnek (kubw-01) |
|-----|------|--------|------------------------|
| `ens192` | Cluster network (K8s API, pod-pod, Cilium) | 10.111.73.0/24 | 10.111.73.71/24, GW 10.111.73.1 |
| `ens224` | Public — sadece gateway routing için (kendi IP outbound'ta kullanılmaz) | 212.2.200.192/27 | 212.2.200.194/27, GW 212.2.200.193 |
| `dummy0` | MTA outbound IP havuzu (`/32` per IP) | 212.2.200.x + 212.2.203.x | 24 IP (aşağıdaki tabloya bak) |

**Default route ens192 üzerinden (cluster)**, ens224 sadece policy route table 100 için.

## Policy routing (table 100)

`dummy0`'a eklenen her `/32` IP için:
```
ip rule add from <IP> table 100
```
Table 100 default route'u ise `ens224` üzerinden gateway 212.2.200.193'e:
```
ip route replace default via 212.2.200.193 dev ens224 onlink table 100
```

Sonuç: kumomta `bind()` ile 212.2.200.X kaynak IP'siyle paket çıkarttığında,
kernel önce rule listesini tarar, "from 212.2.200.X" eşleşmesi gelir, table 100
kullanılır, paket ens224'ten 212.2.200.193 gateway'e gider.

## Per-worker IP partition (kritik tablo)

Tüm 42 source IP'si 5 worker'a paylaştırılmış. Her worker'ın `mta-ips.sh`'i
SADECE kendi pay'ını ekler. Lua policy `/proc/net/fib_trie` taraması yapıp
local IP'leri tespit eder ve diğer worker'ların source'larını skip eder
(`EADDRNOTAVAIL` hatasını önlemek için).

| Worker | ens192 (cluster) | ens224 (public GW) | dummy0 — 212.2.200.x | dummy0 — 212.2.203.x | Toplam dummy0 |
|--------|------------------|---------------------|----------------------|----------------------|---------------|
| kubw-01 | 10.111.73.71 | 212.2.200.194 | 162-171 (10) | 146-158, 162-163 (15) | 25 |
| kubw-02 | 10.111.73.72 | 212.2.200.195 | 172-181 (10) | 164-177 (14) | 24 |
| kubw-03 | 10.111.73.73 | 212.2.200.196 | 182-190, 200 (10) | 178-190, 194 (14) | 24 |
| kubw-04 | 10.111.73.74 | 212.2.200.197 | 201-210 (10) | 195-208 (14) | 24 |
| kubw-05 | 10.111.73.75 | 212.2.200.198 | 211-220 (10) | 209-222 (14) | 24 |

> NOT: 24-25 IP per worker = 121 toplam. Bunun 42'si "resmi source pool"
> (src-200-200..220 + src-203-200..220), kalan ~79'u rezerv / warmup için
> ön-tahsis edilmiş.

## `/usr/local/bin/mta-ips.sh` — DOĞRU içerik (per worker)

⚠️ **MEVCUT DURUM (2026-05-11):** Her 5 worker'da da bu dosya BOZUK — `$i` yerine
`\` karakteri var. `2>/dev/null` ile silenced, ama reboot olursa dummy0 IP'siz
kalır. IP'ler bugün ens224 üzerinde NetworkManager profile'ında kalıcı (muhtemelen),
o yüzden cluster çalışmaya devam ediyor. Düzeltme planı backup README'sinde.

### Doğru versiyon — kubw-01

```bash
#!/bin/bash
set -e

# dummy0 oluştur (varsa hata vermez)
ip link add dummy0 type dummy 2>/dev/null || true
ip link set dummy0 up

# 212.2.200.x partition
for i in 162 163 164 165 166 167 168 169 170 171; do
  ip addr add "212.2.200.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.200.${i}" table 100 2>/dev/null || true
done

# 212.2.203.x partition
for i in 146 147 148 149 150 151 152 153 154 155 156 157 158 162 163; do
  ip addr add "212.2.203.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.203.${i}" table 100 2>/dev/null || true
done

# Table 100 default route
# `onlink` flag: kernel reachability check'i bypass eder. NetworkManager
# kubw-02'de gateway-yakın IP'yi (212.2.200.195/27) yüklemediği için
# "Nexthop has invalid gateway" hatası 2026-05-11'de gözlendi. onlink ile
# gateway "directly attached" varsayılır, route deterministik kalır.
ip route replace default via 212.2.200.193 dev ens224 onlink table 100
```

### Worker-bazında değişen iki `for` döngüsü

Sadece iki `for` listesi değişir, gerisi aynı:

| Worker | `212.2.200.x` listesi | `212.2.203.x` listesi |
|--------|------------------------|------------------------|
| kubw-01 | 162 163 164 165 166 167 168 169 170 171 | 146 147 148 149 150 151 152 153 154 155 156 157 158 162 163 |
| kubw-02 | 172 173 174 175 176 177 178 179 180 181 | 164 165 166 167 168 169 170 171 172 173 174 175 176 177 |
| kubw-03 | 182 183 184 185 186 187 188 189 190 200 | 178 179 180 181 182 183 184 185 186 187 188 189 190 194 |
| kubw-04 | 201 202 203 204 205 206 207 208 209 210 | 195 196 197 198 199 200 201 202 203 204 205 206 207 208 |
| kubw-05 | 211 212 213 214 215 216 217 218 219 220 | 209 210 211 212 213 214 215 216 217 218 219 220 221 222 |

## `/etc/systemd/system/mta-ips.service`

```ini
[Unit]
Description=MTA dummy0 IP setup
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/mta-ips.sh
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
```

Aktivasyon:
```bash
chmod +x /usr/local/bin/mta-ips.sh
systemctl daemon-reload
systemctl enable --now mta-ips.service
systemctl status mta-ips         # active (exited) görmen lazım
```

## NetworkManager profile (ens192 ve ens224)

VM provisioning sırasında NetworkManager ile kurulur. Tipik profile (kubw-01):

### ens192 (cluster)
```bash
nmcli con add type ethernet con-name ens192 ifname ens192 \
  ipv4.method manual \
  ipv4.addresses 10.111.73.71/24 \
  ipv4.gateway 10.111.73.1 \
  ipv4.dns "10.111.74.10 8.8.8.8" \
  ipv4.dns-search smartmessage.com \
  ipv4.route-metric 100 \
  connection.autoconnect yes
```

### ens224 (public)
```bash
nmcli con add type ethernet con-name ens224 ifname ens224 \
  ipv4.method manual \
  ipv4.addresses 212.2.200.194/27 \
  ipv4.never-default yes \
  ipv4.route-metric 200 \
  connection.autoconnect yes
```

> `ipv4.never-default yes` ÖNEMLİ — ens224'ün main routing table'a default route
> eklemesini engeller. Default route sadece ens192'den gider, ens224 sadece
> policy table 100 için.

## Doğrulama (cluster çalıştıktan sonra)

```bash
# Worker'a SSH ile bağlan (veya kubectl debug node)
ip -br link show              # ens192 UP, ens224 UP, dummy0 UP
ip -br addr show dummy0       # 24-25 adet /32 IP gözükmeli
ip rule show | grep "from 212.2" | wc -l   # 24-25 satır
ip route show table 100       # default via 212.2.200.193 dev ens224

# kumomta pod'undan outbound test (IP partition doğru çalışıyor mu)
kubectl exec -n smp-mta -it daemonset/smpmta -c smpmta -- \
  curl --interface 212.2.200.200 ifconfig.me
# 212.2.200.200 dönerse OK
```

## Bilinen problemler

1. **2026-05-11 audit:** `mta-ips.sh` 5 worker'da da bozuk (`$i` yerine literal `\`).
   `od` byte-level kontrolü: `212.2.200.\/32` formatında. Cluster çalışıyor çünkü
   IP'ler ens224'te NetworkManager tarafından kalıcı set edilmiş ve `ip rule`
   entry'leri kernel'de duruyor. **2026-05-11'de fix uygulandı** — tüm 5 worker'da
   doğru script + `onlink` flag eklendi. `bash -n syntax OK`, `systemctl is-active
   = active`. Backup eski script: `/usr/local/bin/mta-ips.sh.bak-2026-05-11`.
2. **kubw-04 ve kubw-05'te `mta-ips.service` FAILED state** (script bozukluğunun
   sistematik sonucu — exit code != 0). 2026-05-11 fix sonrası **her ikisi de active**.
3. **kubw-02'de NetworkManager `212.2.200.195/27` yüklemedi (anomalous)** —
   NM profile (`/etc/NetworkManager/system-connections/ens224.nmconnection`) bu
   IP'yi içeriyor ama runtime'da düştü. NM journal'da hata yok (rotated). Sonuç:
   gateway-reach yok → `ip route replace default via 212.2.200.193` "invalid
   gateway" hatası verdi (2026-05-11). Fix:
   - Anlık: `ip addr add 212.2.200.195/27 dev ens224` (kernel-level) + `nmcli
     device reapply ens224`
   - Kalıcı koruma: mta-ips.sh'e `onlink` flag eklendi (kernel reachability
     bypass) — reboot'ta NM yine yanlış yüklese bile route deterministik çalışır.
   - **Open task:** NM neden .195'i atladı? journalctl'de log yok (rotated).
     Reboot test gerek.
3. **IPv6 MX bind failure (2026-05):** kumomta smtp client IPv6 MX'leri deniyordu,
   bind fail oluyordu. `/etc/sysctl.d/99-disable-ipv6.conf` ile sistem-wide IPv6
   kapatıldı (bak: [02-vm-os.md](02-vm-os.md)).
4. **ARP flap riski (paylaşımlı /27 VLAN):** Aynı subnet'te 5 worker olduğu için
   IP'ler her worker'da DUPLICATE yapılırsa ARP flap olur. Per-worker partition
   bu yüzden kritik — bir worker'ın IP'si diğerinde olmamalı.

---

## Fix Runbook (operator manuel uygulama)

⚠️ **PRODUCTION WRITE — operator Mac'inde uygulanır, Claude bu dosyaları otomatik
yazmaz.** Aşağıdaki adımlar `~/.ssh/prod-mta-thor` SSH key'iyle her worker'a tek tek.

### §X.0 Ön koşul — NetworkManager profile audit

Tüm 5 worker'da ens224 üzerindeki secondary IP'lerin kalıcı NM profile'da olduğunu
doğrula. Eğer evet → dummy0 fix güvenli (paralel ekleme, ARP flap olmaz çünkü
NM ens224'te zaten yayın yapıyor). Hayır ise → dummy0'a aktarmadan önce IP'leri
ens224'ten çıkarmak şart (yarış durumu).

```bash
for N in 71 72 73 74 75; do
  echo "===== 10.111.73.$N ====="
  ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.$N \
    'sudo nmcli con show ens224 | grep -E "ipv4.addresses|ipv4.never-default"'
done
```

Beklenen çıktı per worker:
```
ipv4.addresses:    212.2.200.194/27, 212.2.200.162/32, 212.2.200.163/32, ...
ipv4.never-default: yes
```

Eğer sadece `212.2.200.194/27` (gateway IP) varsa → IP'ler **runtime'da set
edilmiş, NM profile'da YOK** → reboot riski çok yüksek, ayrı bir
plan gerekir (NM profile update + dummy0 setup atomic).

### §X.1 Doğru `mta-ips.sh` content (per worker)

**Ortak header** (5 worker'da aynı):
```bash
#!/bin/bash
set -e

# dummy0 interface (idempotent)
ip link add dummy0 type dummy 2>/dev/null || true
ip link set dummy0 up
```

**Worker-specific for loops** — yalnızca aşağıdaki iki for döngüsünün IP listesi
farklı. Diğer her şey aynı.

#### kubw-01 (10.111.73.71)
```bash
for i in 162 163 164 165 166 167 168 169 170 171; do
  ip addr add "212.2.200.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.200.${i}" table 100 2>/dev/null || true
done

for i in 146 147 148 149 150 151 152 153 154 155 156 157 158 162 163; do
  ip addr add "212.2.203.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.203.${i}" table 100 2>/dev/null || true
done
```

#### kubw-02 (10.111.73.72)
```bash
for i in 172 173 174 175 176 177 178 179 180 181; do
  ip addr add "212.2.200.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.200.${i}" table 100 2>/dev/null || true
done

for i in 164 165 166 167 168 169 170 171 172 173 174 175 176 177; do
  ip addr add "212.2.203.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.203.${i}" table 100 2>/dev/null || true
done
```

#### kubw-03 (10.111.73.73)
```bash
for i in 182 183 184 185 186 187 188 189 190 200; do
  ip addr add "212.2.200.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.200.${i}" table 100 2>/dev/null || true
done

for i in 178 179 180 181 182 183 184 185 186 187 188 189 190 194; do
  ip addr add "212.2.203.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.203.${i}" table 100 2>/dev/null || true
done
```

#### kubw-04 (10.111.73.74)
```bash
for i in 201 202 203 204 205 206 207 208 209 210; do
  ip addr add "212.2.200.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.200.${i}" table 100 2>/dev/null || true
done

for i in 195 196 197 198 199 200 201 202 203 204 205 206 207 208; do
  ip addr add "212.2.203.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.203.${i}" table 100 2>/dev/null || true
done
```

#### kubw-05 (10.111.73.75)
```bash
for i in 211 212 213 214 215 216 217 218 219 220; do
  ip addr add "212.2.200.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.200.${i}" table 100 2>/dev/null || true
done

for i in 209 210 211 212 213 214 215 216 217 218 219 220 221 222; do
  ip addr add "212.2.203.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.203.${i}" table 100 2>/dev/null || true
done
```

**Ortak footer** (5 worker'da aynı):
```bash
# Table 100 default route — outbound gateway
ip route replace default via 212.2.200.193 dev ens224 onlink table 100
```

### §X.2 Apply procedure (per worker, sırasıyla)

⚠️ **Önce kubw-05'te uygulanmalı** (FAILED zaten, en az risk).

```bash
# Operator Mac'inde, her worker için:
WORKER_IP=10.111.73.75  # kubw-05; sonraki .74, .71, .72, .73
SSH="ssh -i ~/.ssh/prod-mta-thor thor@$WORKER_IP"

# 1. Backup mevcut script (rollback için)
$SSH 'sudo cp -a /usr/local/bin/mta-ips.sh /usr/local/bin/mta-ips.sh.bak-2026-05-11'
$SSH 'sudo ls -la /usr/local/bin/mta-ips.sh*'

# 2. Yeni script'i yaz (worker-specific — yukarıdaki bloklardan birini al)
# (Burada heredoc ile veya scp ile yaz; örnek kubw-05:)
cat <<'EOF' | $SSH 'sudo tee /usr/local/bin/mta-ips.sh > /dev/null'
#!/bin/bash
set -e

ip link add dummy0 type dummy 2>/dev/null || true
ip link set dummy0 up

for i in 211 212 213 214 215 216 217 218 219 220; do
  ip addr add "212.2.200.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.200.${i}" table 100 2>/dev/null || true
done

for i in 209 210 211 212 213 214 215 216 217 218 219 220 221 222; do
  ip addr add "212.2.203.${i}/32" dev dummy0 2>/dev/null || true
  ip rule add from "212.2.203.${i}" table 100 2>/dev/null || true
done

ip route replace default via 212.2.200.193 dev ens224 onlink table 100
EOF
$SSH 'sudo chmod +x /usr/local/bin/mta-ips.sh'

# 3. Syntax check
$SSH 'sudo bash -n /usr/local/bin/mta-ips.sh && echo SYNTAX-OK'

# 4. Dry-run trace (görsel inceleme — komutlar doğru render oluyor mu)
$SSH 'sudo bash -x /usr/local/bin/mta-ips.sh 2>&1 | head -30'
# Beklenen: "+ ip addr add 212.2.200.211/32 dev dummy0", "+ ip rule add from 212.2.200.211 table 100"
# Eğer "212.2.200./32" görüyorsan → script hala bozuk, dur

# 5. Servisi restart et (state idempotent — IP'ler zaten varsa "File exists" hatası 2>/dev/null'a gider)
$SSH 'sudo systemctl daemon-reload && sudo systemctl restart mta-ips.service'

# 6. Doğrulama
$SSH 'sudo systemctl status mta-ips.service --no-pager | head -10'
# Beklenen: Active: active (exited)
$SSH 'sudo ip -br addr show dummy0'
# Beklenen: 24 IP /32 listelenmeli
$SSH 'sudo ip rule show | grep -c "from 212.2"'
# Beklenen: önceki rule count ile aynı veya az artmış (idempotent)
$SSH 'sudo ip route show table 100'
# Beklenen: default via 212.2.200.193 dev ens224
```

### §X.3 Per-worker order

| Sıra | Worker | Sebep |
|------|--------|-------|
| 1 | kubw-05 | mta-ips.service zaten FAILED, en az risk |
| 2 | kubw-04 | mta-ips.service FAILED, sonra |
| 3 | kubw-01 | active ama bozuk script — risk en yüksek (ES + Grafana + Prom PV pin'leri) |
| 4 | kubw-02 | Dragonfly PV pin — dikkatli |
| 5 | kubw-03 | son |

**Her worker arasında 5-10 dakika bekle**, smpmta pod'unda yeni paket aktarımı
gözlemlenebilsin. Hata olursa rollback (§X.4) hemen.

### §X.4 Rollback (her worker için)

```bash
$SSH 'sudo cp -a /usr/local/bin/mta-ips.sh.bak-2026-05-11 /usr/local/bin/mta-ips.sh'
$SSH 'sudo chmod +x /usr/local/bin/mta-ips.sh'
# Servisi restart etmeye gerek yok — IP'ler kernel'de zaten
$SSH 'sudo systemctl restart mta-ips.service || echo "service fail, rollback ok"'
```

### §X.5 Reboot test (opsiyonel, sadece kubw-05)

Tüm 5 worker fix sonrası, bir worker'ı **kontrollü reboot**:

```bash
# Önce smpmta DaemonSet'te node'u drain et (workload kayma)
kubectl drain prd-x-kubw-05 --ignore-daemonsets --delete-emptydir-data --force
# Drain başarılı olunca:
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.75 'sudo reboot'

# 3-5 dk sonra
sleep 300
kubectl get node prd-x-kubw-05  # NotReady → Ready dönmeli

# Reboot sonrası doğrula
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.75 'sudo ip -br addr show dummy0 | wc -l'
# Beklenen: 24 satır (dummy0 IP'leri otomatik geldi)
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.75 'sudo systemctl status mta-ips.service'
# Beklenen: Active: active (exited)

# Node'u uncordon
kubectl uncordon prd-x-kubw-05
```

Reboot OK ise diğer worker'lar reboot edilebilir (ileride scheduled maintenance).

### §X.6 Long-term: Ansible role'ünden yönet

Şu an `mta-ips.sh` ve `.service` dosyaları hand-managed. Idealde
`roles/mta-network/` role'üyle Ansible'dan yönetilmeli (per-worker IP partition
host_vars'tan gelir). Bu **open task** — `customers/prod-mta/host_vars/`'da
`mta_dummy0_block_200: [162,163,...]` + `mta_dummy0_block_203: [...]` değişkenleri
+ role'ün template'i `mta-ips.sh.j2`. Bu eklenince worker reboot'ta NM + mta-ips
deterministik kalır.
