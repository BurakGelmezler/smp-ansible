# Türkiye Sigorta TEST — Erişim ve Kimlik Bilgileri

> **GİZLİ.** TRS TEST ortamının kritik erişim bilgileri.
> Format: `customers/zurich/docs/ZRH-ACCESS.md` esas alınmıştır.

Son güncelleme: **2026-07-27** (Vault re-init sonrası)

## 1. Vault (ns `smp-secret`)

| Alan | Değer |
|------|-------|
| İmaj | `ghcr.io/smartmessage/vault:v2.0.2` |
| Topoloji | 3 node raft (`vault-vault-0/1/2`) — 1 lider + 2 follower, hepsi voter |
| Seal | Shamir, key-shares=1 / threshold=1 |
| NodePort | API **30820**, UI 30821 |
| In-cluster | `http://vault-vault.smp-secret.svc:8200` |
| **Unseal key** | `qj48Sw20dOMB0qPXeUZrLYHeMMCBjQ9mtXT+1FtOpsI=` |
| **Root token** | `hvs.onD0Az4rlsxU7t6MjPTndJdj` |
| **App token** (policy `smp-app`, period 768h) | `hvs.CAESII_0WdV-3DJKLkj4Lc6PoAf6ZQLaKAkC-MlEJmJzpDF8Gh4KHGh2cy54eXJrTmZkZUJCcDZPSW5EWVZiTFlrSXQ` |
| AppRole `ansible-pki` role_id | `dccd6f9a-ce92-ef08-6bf1-47b846875891` |
| AppRole `ansible-pki` secret_id | `d875e566-abc5-9183-1643-192761a3f048` |

Aynı değerler `customers/turkiyesigorta-test/group_vars/all/vault.yml` içinde **ansible-vault ile şifreli** tutulur; vault parolası SRE kutusunda `~/.trs-vault-pass`. Mirror: `smp/system/root_token`.

### 1.1 Re-init notu (2026-07-27)

Önceki root token geçersizleşti (403); bu imajda `sys/generate-root` da 403 döndüğü için Vault **yeniden init** edildi (raft PVC'leri silinip StatefulSet 0→3). PKI + AppRole + k8s-auth + KV yeniden kuruldu. Data-layer parolaları eski ortamdan kurtarılıp **aynı değerlerle** seed edildi, servisler kesintisiz devam etti.

## 2. Vault KV yapısı (`smp/`)

| Yol | İçerik |
|-----|--------|
| `system/root_token`, `system/ansible_pki_approle` | Operatör |
| `data_layer/sql_{default,replica,common_default,common_replica,admin}` | MSSQL |
| `data_layer/mongo_{default,history,audience,permission,archive}` | MongoDB |
| `data_layer/redis_{default,mta}` | Redis |
| `data_layer/rabbit_{default,admin}` | RabbitMQ |
| `data_layer/ftp_default` | FTP |
| `admin_ui/*` | argocd, grafana, prometheus, jaeger, kibana, longhorn, rancher, haproxy_stats, hubble_ui, seaweed_ui, sonarqube, fortify_ssc, mssql_fortify_sa, smsc_mockup_smpp |
| `pki` / `pki_int` | Root CA (10y) + Intermediate (5y) + 7 rol |

**Seed edilmeyenler** (TRS TEST'te karşılığı yok): `rke2_token`, `gitlab_deploy_token`, `license_*`, `identity/api_ext_client_*`. *(2026-07-31 canlı doğrulandı: `s3_default` + `elastic` VAR — s3 → `data_layer/s3_default`; yanlış-path top-level stray `smp/s3_default` temizlendi.)*

## 3. Erişim yolları

| Hedef | Yöntem |
|-------|--------|
| SRE kutusu (TEST) | PAM DelTTY → `launch 791` — `l1-mipsre01-t`, 172.17.53.26 |
| **API Gateway (TEST)** | PAM DelTTY → **`launch 822`** — `mipapigw01-t`, 172.17.1.141 |
| PROD SRE / APIGW | `launch 860` · `launch 861` / `862` |
| kubectl (SRE) | `sudo /usr/local/bin/kubectl --kubeconfig /root/.kube/config` |
| Data VM'ler | SRE'den parolasız SSH — redis .23, rabbit .22, mongo .24 |

## 4. Ortam adresleri

| Ne | Adres |
|----|-------|
| UI | `https://smp-test-app.turkiyesigorta.com.tr` |
| API | `https://smp-test-api.turkiyesigorta.com.tr` |
| Eski (korunuyor) | `https://iletitest.turkiyesigorta.com.tr` |
| Cluster ingress | IngressClass `nginx` → controller `k8s.io/ingress-man`, NodePort 30443 |
| API Gateway | 172.17.1.141 → upstream: 3 worker `:30443` |

> DNS'te `smp-test-*` kaydı **henüz yok** — CoreDNS hosts girdisi + istemci `/etc/hosts` ile çalışılıyor. Müşteri talebi: `TRS-APIGW-Gecis-Talebi` dokümanı.

## 5. Data layer

| Servis | Adres | vault-agent |
|--------|-------|-------------|
| Redis (standalone) | 172.17.53.23:6379 | active |
| RabbitMQ | haproxy → 172.17.53.22:5672 | active |
| MongoDB | 172.17.53.24:27017 | active |
| MSSQL (müşteri) | TS3402-MSSQLTST.trs.local — 172.18.247.41:1433 | — |

Mongo: **tek DB `smartmessage`** (2026-07-27 konsolidasyonu — 16 adet `smdev_*` + `SmartMessage` birleştirildi, 3.886.564 doküman). Yedek: `~/trs-mongo-FULL-backup-20260727.tar` (SRE home).

## 6. API Gateway (TEST) — kurulum durumu

| Bileşen | Durum |
|---------|-------|
| nginx | 1.31.1 (özel build) + brotli modülleri |
| fail2ban (edge-security) | active |
| vhost'lar | smp-test-api, smp-test-app, iletitest |
| firewalld | active — ssh, 25/80/443/465/587/9100/9113 açık |
| vault-agent | **kurulmadı** — GW→Vault 30820 kapalı |
| Sertifika | geçici self-signed; gerçek wildcard müşteri paketiyle yüklenecek |

## 7. Açık işler

- GW → Vault `30820` firewall kuralı (vault-agent için)
- Gerçek wildcard sertifikanın Vault'a yüklenmesi
- Observability stack (Loki dahil) → promtail
- `vendor_rpms_fail2ban:2.15.6` publish
- SQL + RabbitMQ parolalarının rotasyonu
