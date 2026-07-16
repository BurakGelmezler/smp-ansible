# Migros — Kurulum Dersleri / Gotchas (Lessons Learned)

> Migros 2.14.6 AKS bring-up + login devreye alma sürecinde çıkan **tüm dersler**.
> Amaç: bir sonraki kurulumda (Migros prod genişleme / yeni müşteri) aynı tuzaklara düşmemek.
> Müşteri-yüzü önkoşullar [SMP-Kurulum-On-Gereksinimler.docx] + [preflight-access.yml]'de; bu belge **bizim deployment/config derslerimiz**.

---

## A. Cluster / Platform (AKS)
- **AKS managed** — `k8s.yml` YOK (RKE2 değil). Ingress = AKS app-routing internal LB `10.33.45.11` (ingressClass `webapprouting.kubernetes.azure.com`).
- **Chart drift (KRİTİK):** deployed `smp-api 1.0.1` ≠ local `develop` (develop yeni subchart'lar ekliyor: smp-datapipelines-api vb.). Local chart'la `helm upgrade` → Migros'ta olmayan servisleri deploy eder. Deployed chart **release secret'inden geri kurulamıyor** (subchart içeriği saklanmıyor). → Temiz upgrade için `customers/migros/values/` + birebir 1.0.1 chart gerekir.
- **Image-revert riski:** image'lar `kubectl set image` ile 2.14.6'ya çekilmiş ama helm values per-subchart `2.14.5` diyor → düz `helm upgrade` 2.14.6→2.14.5 GERİ ALIR. Upgrade öncesi tüm tag'leri 2.14.6'ya pinle.
- Helm release'leri: smp-api/ui/worker/router (chart 1.0.1, app 2.14.4 ama image 2.14.6), vault, smp-sre.

## B. Identity / Login (en uzun saga)
- **`publicAuthority` eksikse login kırılır (ANA DERS):** `global.globalApiConfig.identityConfig.publicAuthority` → IS deployment'ında `SmartMessage__IdentityServerConfig__Authority` env'ine map olur; OIDC discovery'nin `issuer`/endpoint'lerine public URL'i basar. Eksikse browser **cluster-içi DNS** issuer alır → login fail. (Birebir ZRH 2026-04-27 outage.)
- **`authority` İÇ kalır, `publicAuthority` PUBLIC** (asimetrik): pod'lar discovery'yi içeriden çeker; discovery doc public issuer raporlar → JWT iss eşleşir. İkisini de public yaparsan pod'lar (CoreDNS yoksa) discovery çekemez → 401/500.
- **CoreDNS-custom (KRİTİK):** IS, `GetResourceOwnerToken`'da kendi discovery'sini `IdentityServerConfig.Authority`'den (public) çeker → public host'u **cluster içinde resolve edebilmeli**. `kube-system/coredns-custom` `dns.override` hosts bloğuna `10.33.45.11 smp-api/app/r/cdn.migrosduyuru.com` ekle (MEVCUT Azure host'larını KORU) + coredns rollout restart. (Pod-bazlı hostAlias da olur ama cluster-geneli temiz.)
- UI apiBase = `envjs` configmap (env var değil); ingress host'ları + envjs + publicAuthority hepsi `smp-*.migrosduyuru.com` olmalı.

## C. DB Schema Parity (gerçek kök sebep — müşteri tekrar ederse buradan başla)
- **Müşteri Oracle şeması 2.14.6 EF entity'leriyle KOLON-TAM olmalı.** Migros identity şeması **elle yönetiliyor** (`__EFMigrationsHistory` yok) → drift otomatik yakalanmaz; eksik kolon = login/dashboard'da `ORA-00904` 500.
- **YÖNTEM = entity-diff (repo entity'si authoritative, PG DDL DEĞİL):** repo'daki C# entity'yi oku (`Account.cs`, `User.cs`, `Campaign.cs`...) → scalar property'leri (navigation hariç) → Oracle tablosuyla diff → eksikleri ekle. Tip map: string→NVARCHAR2, int/enum→NUMBER, Guid→RAW(16), DateTime→TIMESTAMP, bool→NUMBER(1)/CHAR(1). Kolon adı = PascalCase'in UPPERCASE'i.
- Düzeltilenler: `IM_USER`(AVATARURL) · `CO_ACCOUNT`(PreferredLocalization, DefaultRegion, CountryId, CityId) · `CM_CAMPAIGN`(LastActivityAt + IsArchived/ArchivedAt/ArchiveStorageRef/ArchiveBlobPrefix/ArchiveChecksum/ArchiveJobRunId) · `CB_TEMPLATE`(Status, SubmittedBy/At, ReviewedBy/At, RejectReason).
- **`IM_ROLE.TYPE` NULL → backfill:** token-claim üretimi (`GetUserRoleTypesAsync` `r.Type` GetInt32) NULL'da patlar (`ORA-50032`). Kural: NAME='Administrator'→2, diğer→1 (RoleType: None0/Standard1/Admin2/SuperAdmin3).
- **Müşterinin verdiği PG DDL EKSİK olabilir** (CM_CAMPAIGN'da sadece LASTACTIVITYAT vardı, archive 6'lısı yoktu) → her zaman repo entity-diff ile teyit et.
- **TODO:** tam schema-parity audit TÜM servisler (identity/common/campaign/contentbuilder/audience/...) — gap çok-servisli.

## D. Per-servis Oracle user'ları (isim tuzağı)
- `SMPIDENTITY` · `SMPCOMMON` · **`SMPCAMPAIGNMANAGER`** (SMPCAMPAIGN DEĞİL!) · `SMPCONTENTBUILDER` = hepsi pwd `<Vault:_infra/oracle_user_password>` (DBA-set). Bağlandılar + `ALTER TABLE` (DDL) yetkisi var.
- Ders: şema user adını connstr'dan (`User Id=...`) al; tahmin etme. `SMPCAMPAIGN` ORA-01017 verdi = yanlış username, şifre değil.

## E. Account modülleri
- `CO_ACCOUNTMODULE` (AccountId→**MODULEID** Guid; `CO_MODULE` referans tablosu Guid↔NAME/TYPE). Admin account'u ("SmartMessage Initial Account") 6/19 modüldü → tümünü açtık. ModuleEnum framework'te (`_smpp-framework/.../ModuleEnum.cs`).

## F. Ağ / Air-gap
- **Data-layer + nginx VM'leri AIR-GAPPED** (ghcr + internet = HTTP 000, doğrulandı). → ya pod-stage workaround (smp-sre ghcr'dan çeker, VM'e scp) **ya da Seçenek B: ghcr egress aç** (`ghcr.io` + `pkg-containers.githubusercontent.com` :443). Karar: B (egress açılacak; preflight ❌ ile gösterir).
- **RHEL 9.4 EUS duvarı:** ghcr'daki vendored RPM'ler el9_8 (openssl 3.5) → EUS 9.4 openssl 3.0.7 ile uyumsuz (OPENSSL_3.2/3.5 sembol). → erlang 27.3.3 (EUS-native), nginx 1.24 (RHEL appstream module-stream), brotli kaynaktan `--with-compat`.

## G. nginx / Azure HA
- **keepalived Azure'da ÇALIŞMAZ** (L2 multicast/VRRP + gratuitous-ARP bloklu) → HA = **Azure Standard LB (L4 passthrough)**; nginx TLS/brotli/fail2ban aynen kalır. Detay: [MIG-NGINX-AZURE-HA.md].
- nginx Azure'a **taşındı ve kuruldu** (2 VM: 10.33.44.10/11; nginx 1.24 + brotli + 12-jail fail2ban + apgw cert-upload). HA = Azure Std LB (keepalived Azure'da çalışmaz).

## H. Vault
- **Shamir seal:** pod recreate'te sealed gelir (tekrarlayan) → AWS KMS auto-unseal kalıcı çözüm (BEKLEMEDE; egress #14).
- **NodePort 30820** (8200 değil) — VM'lerden vault-agent buraya bağlanır.
- `smp/data_layer/_infra` = infra metadata konvansiyonu; app cred'leri `smp/data_layer/{sql,redis,rabbit,mongo}_*`; cert `smp/certificates/apgw_tls` (wildcard *.migrosduyuru.com YÜKLÜ, 2027'ye geçerli).

## I. Boşa kürek çekilen izler (TEKRAR ETME)
- **captcha** (LOGIN_CAPTCHA_ENABLED=0, CO_PARAMETER pod-belleğinde cache; "0 ise cache de 0" → captcha sebep değildi).
- **HTTPS-upgrade / sahte cert** (ingress :443 "Kubernetes Ingress Controller Fake Certificate"; login POST HTTP'de çalışıyor).
- "POST IS'e ulaşmıyor" (stale gözlem). Server-side (CORS/preflight/HTTP) HEP sağlamdı — kök sebep DB şemasıydı.

## J. Rotasyon gereken credential'lar (transcript/log'a düştü)
admin `<Vault:_infra/admin_login_password>` · Oracle `<Vault:_infra/oracle_user_password>` · Redis `<Vault:redis_default>` · SSH `<Vault:_infra/ssh_password>` · Vault root token · apgw-cert-write scoped token.

---

## Doğrulama
Bu derslerin **müşteri-yüzü olanları** (erişim/cert/DNS/KMS/ghcr/ClamAV/OS/Vault) → [SMP-Kurulum-On-Gereksinimler.docx] (EK-A 15 satır) + [preflight-access.yml] ile otomatik kontrol edilir. **Deployment/config dersleri** (B/C/D/E + I) bu belgede + memory'de.

*SmartMessage Platform — Migros · 2026-06-30*
