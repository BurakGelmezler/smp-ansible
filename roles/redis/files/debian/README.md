# Redis .deb packages — GHCR artifact kaynağı (bu dizin artık boş)

2026-07-30: bu paketler artık bu dizine gömülü değil — GHCR'a
`vendor_debs_redis-<ver>:{{ smp_version }}` OCI artifact'ı olarak push
edilip `roles/redis/tasks/install.yml` tarafından `oras pull` ile
çekiliyor. Bu dosya, o artifact'ın İÇERİĞİNİN ne olması gerektiğinin
referansı olarak kalıyor (push eden kişi için).

Kaynak: Redis Ltd'in resmi apt reposu (`https://packages.redis.io/deb noble/main`),
`packages.redis.io` internet erişimi olan bir Ubuntu 24.04 (Noble) sunucusundan
`apt-get download` ile çekildi (2026-07-29, AlternatifBank test sunucusu
tst-x-ubnt-01 üzerinden). Ubuntu'nun kendi `archive.ubuntu.com` deposu DEĞİL —
Ubuntu'nun kendi `redis-server` paketi 7.0.15 (eski major, TLS derleme garantisi
yok), bu yüzden Redis Ltd'in kendi resmi build'i tercih edildi.

## Artifact içeriği (2 layer)

- `redis-server_6%3a<version>-1rl1~noble1_amd64.deb`
- `redis-tools_6%3a<version>-1rl1~noble1_amd64.deb` — **zorunlu bağımlılık**
  (`redis-server` paketi `redis-tools (= <aynı versiyon>)`'a sabit bağımlı;
  ikisi birlikte, tek `apt-get install` transaction'ında kurulmalı).

Doğrulanmış/aktif versiyon: `8.6.2` — `releases/v2.14.7.yml` pinine
(`versions.redis: "8.6"`, `versions.redis_patch: "2"`) tam uyumlu,
AlternatifBank bu sürümü kullanıyor. Artifact tag'i
`roles/redis/tasks/install.yml`'in `{{ redis_version }}.{{ redis_patch_version }}`
ifadesinden türediği için (`vendor_debs_redis-8.6.2`), versiyon pini
değişirse (ör. `8.8.x`'e geçilirse) o versiyonun `.deb` çifti YENİ bir
tag altında (`vendor_debs_redis-8.8.x`) ayrıca push edilmeli.

## Neden TLS destekli

Bu paketler `libssl.so.3`'e link'li (doğrulandı: `ldd redis-server` → libssl3) —
kaynaktan `BUILD_TLS=yes` ile derlemenin yerini tutuyor.

## systemd notu

Paket kendi `redis-server.service` unit'ini (+ `Alias=redis.service`) getiriyor.
`install.yml` bunu kurulumdan hemen sonra **mask'lıyor** — asıl servis yönetimi
`roles/redis/tasks/configure.yml`'in kendi templediği `/etc/systemd/system/redis.service`
unit'i üzerinden yapılıyor (aynı binary `/usr/bin/redis-server`, aynı config
dizini, sadece hangi unit'in enable/start ettiği değişiyor — çakışma önlendi).
