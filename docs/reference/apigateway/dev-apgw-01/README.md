# dev-apgw-01 — Nginx API Gateway Snapshot (ESKİ)

Bu dizin `dev-apgw-01` (10.111.68.82) DMZ host'undan **Ansible öncesi manuel çağdan kalma** bir nginx config snapshot'ıdır. **Bu dosyalar kurulumda kullanılmaz, güncel yapılandırmayı yansıtmaz.**

## Tarihsel not — neden "eski"

- `nginx.conf` → `user root;` ile çalışıyor (custom kurulum kalıntısı). Ansible role standartı `user nginx;`.
- `smp-reverse-proxy.conf` → 11 vhost + 13 upstream. Güncel `inventory/dev/apigateway.yml` 5 vhost + 13 upstream tanımlıyor; aradaki 6 vhost obsolete (eski API path'leri, kaldırılmış servisler).

## Güncel kaynak nerede

| Ne | Nerede |
|---|---|
| Role kodu (template'ler) | `roles/nginx/templates/{nginx.conf.j2, stream.conf.j2, vhost.conf.j2, upstreams.conf.j2}` |
| Dev inventory değişkenleri | `inventory/dev/apigateway.yml` (CDN cache + 13 Connect upstream + SMTP stream proxy) |
| UAT inventory | `inventory/uat/apigateway.yml` |
| PROD inventory | `inventory/prod/apigateway.yml` |
| Zurich inventory | `customers/legacy-prod/apigateway.yml` |
| Playbook | `playbooks/apigateway.yml` |

## Neden hâlâ saklanıyor

Orijinal amacıyla repoya konulmuştu: CDN proxy cache ayarları + Connect upstream IP/port listesi kaybolmasın diye. O içerik Ansible role + dev inventory'sine aktarıldı; yine de tarihsel referans olarak silinmedi. Gerekirse (örn. eski bir vhost'u araştırırken) buradan bakılır.

## Dosyalar

| Dosya | Boyut | İçerik |
|---|---|---|
| `nginx.conf` | 32 satır | Ana config, eski `user root;` kurulumu |
| `smp-smtp.conf` | 41 satır | SMTP stream proxy (25/465/587) — dev/apigateway.yml `nginx_stream_proxies` ile güncel |
| `dev-cdn.conf` | 33 satır | CDN vhost `dev-cdn.aka.sm` — role `vhost.conf.j2` + `cdn: true` ile güncel |
| `smp-reverse-proxy.conf` | 879 satır | 11 vhost + 13 upstream — dev/apigateway.yml 5 vhost olarak güncellenmiş, fazla 6 vhost obsolete |

İleride temizleme kararı: ya aynen arşiv olarak kalır, ya da `git rm` ile tamamen silinir (git history'de zaten kalır).
