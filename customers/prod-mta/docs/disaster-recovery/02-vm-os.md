# 02 — VM OS Prep (sysctl, firewalld, timezone, DNS, kernel modules)

## OS

- **Distribution:** Rocky Linux 9.7 (Blue Onyx)
- **Kernel:** 5.14.0-611.36.1.el9_7.x86_64
- **SELinux:** Permissive (CLAUDE.md standardı)
- **Install profile:** Minimal + Development Tools

## Timezone

```bash
timedatectl set-timezone Europe/Istanbul
```

## DNS resolver

Master ve workers — Doruk DC internal DNS (10.111.74.10) + 8.8.8.8 fallback.

`/etc/resolv.conf` (NetworkManager profile ile yönetilir, MANUEL YAZMA):
```
search smartmessage.com
nameserver 10.111.74.10
nameserver 8.8.8.8
```

NetworkManager'ın bunu ezmemesi için:
```bash
cat > /etc/NetworkManager/conf.d/99-no-dns.conf <<'EOF'
[main]
dns=none
EOF
systemctl restart NetworkManager
```

## Firewalld — DISABLE + MASK (kritik!)

RKE2 docs Rocky/RHEL için resmi tavsiye. Cilium + iptables zaten cluster filtreleme
yapıyor; firewalld bindirince ingress-nginx admission webhook 502 gibi sessiz bug'lar
çıkıyor (Bulutistan PROD 2026-05-03 deneyimi).

```bash
systemctl disable --now firewalld
systemctl mask firewalld
```

Doğrulama:
```bash
systemctl is-enabled firewalld    # masked
systemctl is-active firewalld     # inactive
```

## Sysctl dosyaları

`/etc/sysctl.d/` altında **4 dosya** var. Sırası önemli (lexical order).

### 1. `99-disable-ipv6.conf` (IPv6 disable — MTA için kritik)

⚠️ **NEDEN:** kumomta smtp client domain MX'leri lookup ederken IPv6 AAAA kayıtlarını
da denerdi. Sistem IPv6 ENABLED ise IPv6 socket'i açmaya çalışıyor, bind fail
oluyor (Doruk DC'nin worker'larında IPv6 routable değil), her domain için
gecikme/timeout yaşanıyordu. Sistem-wide IPv6 kapatıldı (2026-05).

```ini
net.ipv6.conf.all.disable_ipv6=1
net.ipv6.conf.default.disable_ipv6=1
```

Eğer ileride IPv6 destekleniyorsa:
- kumomta config'ten `prefer_ipv4 = true` set et
- VEYA sistem IPv6 stack'ini route ile filtrele

### 2. `99-rke2.conf` (RKE2 + bridge filtering)

```ini
net.bridge.bridge-nf-call-iptables = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward = 1
```

Modüller (aşağıda) bridge ve overlay'i yüklediği için bu sysctl'ler etkili olur.

### 3. `99-sysctl.conf` (sysctl.conf symlink)

`/etc/sysctl.conf` → `/etc/sysctl.d/99-sysctl.conf` symlink. Default boş, override
gerekmez.

### 4. `99-zzz-override_cilium.conf` (Cilium rp_filter override)

```ini
# Cilium interface'lerinde rp_filter kapalı, çünkü mangled packet drop olabiliyor
-net.ipv4.conf.lxc*.rp_filter = 0
-net.ipv4.conf.cilium_*.rp_filter = 0
# Kernel max(all, {dev}) kullanır, all=0 olmazsa lxc*/cilium_* etkisiz kalır
net.ipv4.conf.all.rp_filter = 0
```

`-` prefix = "değer bulunamazsa hata verme" (Cilium henüz interface oluşturmadıysa
ilk boot'ta).

### Uygulama

```bash
sysctl --system     # tüm /etc/sysctl.d/*.conf okunur
# Veya tek dosya:
sysctl -p /etc/sysctl.d/99-disable-ipv6.conf
```

Doğrulama:
```bash
sysctl net.ipv6.conf.all.disable_ipv6        # = 1
sysctl net.ipv4.ip_forward                    # = 1
sysctl net.bridge.bridge-nf-call-iptables    # = 1
sysctl net.ipv4.conf.all.rp_filter           # = 0
```

## Kernel modules (RKE2 prerequisites)

```bash
cat > /etc/modules-load.d/rke2.conf <<'EOF'
br_netfilter
overlay
EOF

modprobe br_netfilter
modprobe overlay
```

Doğrulama: `lsmod | grep -E 'br_netfilter|overlay'`

## Swap (kapalı olmalı)

```bash
swapoff -a
# /etc/fstab'tan swap satırını yorum yap veya sil
sed -i 's/^\([^#].*swap.*\)$/# \1/' /etc/fstab
```

## SELinux

```bash
setenforce 0
# Kalıcı
sed -i 's/^SELINUX=enforcing/SELINUX=permissive/' /etc/selinux/config
```

## Saat senkronizasyonu

```bash
systemctl enable --now chronyd
chronyc tracking
```

## Genel sırasıyla bir VM hazırlama (kopyala-yapıştır)

```bash
# 1. Hostname
hostnamectl set-hostname prd-x-kubw-01     # ya da ilgili node

# 2. Timezone
timedatectl set-timezone Europe/Istanbul

# 3. SELinux permissive
setenforce 0
sed -i 's/^SELINUX=enforcing/SELINUX=permissive/' /etc/selinux/config

# 4. Swap off
swapoff -a
sed -i 's/^\([^#].*swap.*\)$/# \1/' /etc/fstab

# 5. Firewall mask
systemctl disable --now firewalld
systemctl mask firewalld

# 6. NetworkManager DNS bırak
mkdir -p /etc/NetworkManager/conf.d
cat > /etc/NetworkManager/conf.d/99-no-dns.conf <<'EOF'
[main]
dns=none
EOF

# 7. resolv.conf
cat > /etc/resolv.conf <<'EOF'
search smartmessage.com
nameserver 10.111.74.10
nameserver 8.8.8.8
EOF
chattr +i /etc/resolv.conf  # NM ezmesin diye opsiyonel

systemctl restart NetworkManager

# 8. Kernel modules
cat > /etc/modules-load.d/rke2.conf <<'EOF'
br_netfilter
overlay
EOF
modprobe br_netfilter
modprobe overlay

# 9. Sysctl — 99-disable-ipv6, 99-rke2, 99-zzz-override_cilium (yukarıdaki içerikleri yaz)
# Sonra:
sysctl --system

# 10. Doğrulama
sysctl net.ipv6.conf.all.disable_ipv6   # 1
sysctl net.ipv4.ip_forward              # 1
lsmod | grep br_netfilter               # var
systemctl is-active firewalld           # inactive
```
