# API-Gateway nginx 1.31.1 → 1.31.2 — aşamalı rollout runbook

**Amaç:** VM API-gateway nginx'i tüm ortamlarda en son mainline (1.31.2; buffer-overflow
fix) sürümüne, **deterministik pin + eşleşen Brotli .so** ile taşımak.

## Mekanizma (neden pin + .so rebuild)
- nginx `mainline`'dan DEĞİL, **GHCR-mirror'lı RPM**'den kurulur: `roles/nginx/tasks/install.yml`
  → `ghcr-pull nginx:<versions.nginx>-1` → `dnf localinstall`. Yani deployed sürüm
  **`platform-artifacts/versions.yml` `nginx:`'e pinli** (mainline yorumu kullanılmayan kalıntı).
- Brotli `.so` (`roles/nginx/files/brotli/`) **statik, sürüme özel** (`--with-compat`).
  `versions.nginx` bump'ında `.so` yeniden derlenmezse ve brotli açıksa **nginx başlamaz**.
- **`customers/prod/apigateway.yml` → `nginx_brotli_enabled: true`** (tek brotli-açık ortam).
  dev/migros/uat/zurich brotli KAPALI → .so uyuşmazlığı onları etkilemez.

## Sıra (KESİNLİKLE bu düzende)
1. **versions.yml bump** — `nginx: "1.31.1"` → `"1.31.2"` (platform-artifacts). ✅ PR ile yapıldı.
2. **RPM re-mirror** — mirror-bundle pipeline `nginx:1.31.2-1` RPM'ini GHCR'a pushlar
   (versions.yml değişince tetiklenir / gerekirse elle `mirror-bundle.yml` dispatch).
   Doğrula: `ghcr.io/smartmessage/nginx:1.31.2-1` mevcut.
3. **Brotli .so rebuild** — smp-ansible Actions → `build-brotli-modules` → `nginx_version=1.31.2`.
   Rocky 9 tabanında derler (gateway glibc/ABI eşleşmesi), `ci/brotli-nginx-1.31.2` branch'ine
   pushlar → PR merge. **Prod rollout'tan ÖNCE .so main'de olmalı.**
4. **Aşamalı playbook** (`playbooks/apigateway.yml`, her ortam kendi `apigateway.yml` inventory'siyle):
   - **4a. dev** → `-i inventory/dev/apigateway.yml` (brotli kapalı, düşük risk). Doğrula: `nginx -v` = 1.31.2, `curl -I` gateway ayakta.
   - **4b. migros** → `-i customers/migros/apigateway.yml`. Doğrula.
   - **4c. uat** → `-i customers/uat/apigateway.yml`. Doğrula.
   - **4d. zurich** → `-i customers/zurich/apigateway.yml` (customer prod — bakım penceresi). Doğrula.
   - **4e. prod** → `-i customers/prod/apigateway.yml` **EN SON, brotli AÇIK**. Önkoşul: adım 3 .so main'de.
     Deploy sonrası: `nginx -t` (modül yüklendi mi), `systemctl status nginx`, `curl -H 'Accept-Encoding: br' -I <vip>` → `Content-Encoding: br`. .so yüklenmezse `nginx_brotli_enabled: false` ile geç + .so'yu sonra düzelt.

## Rollback
Her ortam bağımsız: `versions.nginx`'i 1.31.1'e geri al + eski .so (git revert) → playbook re-run.
Prod'da brotli sorunu olursa anlık: `nginx_brotli_enabled: false` + playbook (br kaybı, ama gateway ayakta).

## Notlar
- Her ortam ayrı SSH/inventory erişimi + (customer prod için) bakım penceresi ister; blanket tek-komut yok.
- `nginx_version: "mainline"` default'u install.yml'de RPM için kullanılmıyor; kafa karıştırmamak için ileride kaldırılabilir.
