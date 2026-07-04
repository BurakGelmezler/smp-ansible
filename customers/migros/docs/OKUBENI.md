# Migros API Gateway — Wildcard TLS Sertifika Yükleme

Bu paket, **`*.migrosduyuru.com`** wildcard TLS sertifikanızı SmartMessage Vault'a
yüklemek içindir. Yükleme sonrası API Gateway (nginx) sertifikayı otomatik alır ve
kesintisiz devreye sokar (~30 saniye).

---

## 1) İçerik
| Dosya | Açıklama |
|-------|----------|
| `upload-apgw-cert.sh` | Sertifika yükleme scripti (curl tabanlı) |
| `OKUBENI.md` | Bu dosya |

## 2) Önkoşullar (Migros tarafı)
- Scripti çalıştıracağınız Linux host'tan **SmartMessage Vault'a TCP 30820** erişimi
  - Firewall kuralı: `<bu host>` → `10.33.45.0/24 : 30820`
- `curl` ve `python3` (RHEL/Rocky/Ubuntu'da standart kuruludur)
- Wildcard sertifika dosyalarınız:
  - `*.migrosduyuru.com` sertifika (**tam zincir** önerilir: leaf + intermediate)
  - özel anahtar (private key)

## 3) SmartMessage'in size ilettiği değerler  *(GİZLİ — paylaşmayın)*
```
VAULT_ADDR  = http://10.33.45.7:30820     # alternatif worker IP: 10.33.45.9 / .10 / .12
VAULT_TOKEN = hvs.<SmartMessage-ayrı-güvenli-kanaldan-iletir>
```
> Token yalnızca bu sertifika alanına yazma/okuma yetkisine sahiptir (kısıtlı/scoped).

## 4) Çalıştırma
```bash
chmod +x upload-apgw-cert.sh

export VAULT_ADDR="http://10.33.45.7:30820"
export VAULT_TOKEN="hvs.<SmartMessage-ayrı-güvenli-kanaldan-iletir>"

CERT=wildcard.migrosduyuru.com.crt \
KEY=wildcard.migrosduyuru.com.key \
CHAIN=chain.crt \
  bash upload-apgw-cert.sh
```
> `CHAIN` ayrı CA-zincir dosyanız yoksa verilmesine gerek yok (script `CERT`'i kullanır).
> En sağlıklısı: `CERT` dosyası **leaf + intermediate** zincirini birlikte içersin.

## 5) Beklenen sonuç
```
>> BAŞARILI (HTTP 200). nginx ~30sn içinde yeni sertifikayı alıp reload edecek (kesintisiz).
```
Sertifika yenilendiğinde **aynı komutu tekrar** çalıştırmanız yeterlidir.

## 6) Sorun giderme
| Belirti | Olası neden / çözüm |
|---------|---------------------|
| `dosya okunamadı` | `CERT`/`KEY` yolu yanlış |
| curl takılıyor / `Connection timed out` | TCP 30820 firewall'u açık değil ya da `VAULT_ADDR` yanlış (başka worker IP deneyin) |
| `HTTP 403` | Token hatalı/süresi dolmuş → SmartMessage'a bildirin (yeni token üretilir) |
| `HTTP 503` | Vault geçici erişilemez → birkaç dk sonra tekrar deneyin / SmartMessage'a bildirin |

## 7) Güvenlik
- `VAULT_TOKEN` gizlidir; yalnız bu sertifika alanına erişir. Üçüncü kişilerle paylaşmayın.
- Sızması durumunda SmartMessage token'ı iptal edip yenisini üretir.
- Sertifika trafiği iç ağ (10.33.45.0/24) üzerinden, firewall ile sınırlıdır.

---
*SmartMessage Platform — Migros API Gateway TLS*
