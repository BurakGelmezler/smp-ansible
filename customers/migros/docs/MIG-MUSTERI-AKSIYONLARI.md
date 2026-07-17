# Migros SMP — Müşteriden Beklenen Aksiyonlar

**Sürüm:** SMP 2.15.1 · Azure AKS (managed) · **Tarih:** 2026-07-15
**Platform durumu:** Kuruldu, **2.15.1'e yükseltildi** (2.14.7→2.15.0→2.15.1), sağlıklı, tümüyle ArgoCD/GitOps ile yönetiliyor. Aşağıdaki kalemler **müşteri (Migros) tarafında** tamamlanınca go-live yapılabilir.

> Öncelik: 🔴 go-live blokeri · 🟠 aktif açık konu · 🟡 geçiş/temizlik · ⚪ opsiyonel
> Durum: ⬜ bekliyor · 🔄 devam ediyor · ✅ tamam

---

## A. Erişim (kalıcı, operasyonel süreklilik)

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| A3 | **AKS RBAC** | Azure Kubernetes Service Cluster User + gerekli namespace yetkisi. | 🔴 | 🔄 |
| A4 | SSH 22 — SRE + AKS + data-layer VM + nginx (10.33.44.x) | Yönetim/işletim erişimi. | — | ✅ |

---

## B. Ağ / DNS / TLS — Go-live blokerleri

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| B1 | **Azure Standard LB + public IP** | 2 nginx VM (10.33.44.10/11) önüne Azure Std LB (L4) + **static public frontend IP** — atanan IP: **48.207.241.193**. Health-probe kaynağı **168.63.129.16** NSG'de izinli olmalı. (Keepalived Azure'da çalışmaz.) | 🔴 | 🔄 (public IP config için atandı; dış erişim/NSG tanımları — B4 — henüz yapılmadı → dışarıdan erişim yok) |
| B2 | **Public DNS kayıtları** | `smp-api` · `smp-app` · `smp-r` · `smp-cdn`.migrosduyuru.com → **48.207.241.193** (B1 public IP). | 🔴 | ⬜ |
| B4 | **Inbound firewall** | Internet → Azure LB → nginx: TCP **80, 443** (+ mail için **25/587** — bkz. D). | 🔴 | ⬜ |

---

## C. Aktif açık konu — VNet DNS TCP/53

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| C1 | **VNet DNS TCP/53 erişimi** | AKS subnet'inden (10.33.45.0/24) VNet DNS'e (**10.33.5.4 ve 10.33.5.5**) UDP/53 sağlıklı ve hızlı (<10 ms), ama **DNS-over-TCP yanıtsız**: TCP handshake açılıyor (port erişilebilir) fakat DNS sorgusuna yanıt gelmiyor (time-out). AKS node sağlık kontrolü TCP/53 kullandığından **VnetDNSUnreachable** uyarısı çıkıyor. Bir port bloğu **değil** — handshake sonrası DNS-over-TCP trafiğini kesen katman (firewall/NVA DNS-inspection ya da DNS VIP'in TCP'yi yanıtlamaması) araştırılmalı. Doğrulama: DNS sunucu tarafındaki bir makineden `dig +tcp @10.33.5.4 dbosmartmessage01.migros.local`. | 🟠 | ✅ **ÇÖZÜLDÜ 2026-07-16** |

---

## D. Gönderim domain'i — bounce (MX) geçişi  *(eski sistemden geçiş)*

Eski gönderim sisteminden SmartMessage'a geçişte, **kampanya gönderim domain'inin bounce/geri-dönüş analizi** SmartMessage'a taşınmalıdır. Bounce'lar SmartMessage tarafında SMTP listener (`smp-campaign-wrk-xsmtplistener`) ile toplanır.

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| D1 | **MX / return-path** | Bounce (return-path) domain'inin **MX kaydı** → SmartMessage inbound MTA endpoint'ine (Gateway public IP / ayrılan mail endpoint) yönlendirilmeli. | 🔴 | ⬜ |
| D2 | **Inbound mail portu** | 25 (gerekirse 587) → Gateway → xsmtplistener açılmalı (B4 ile birlikte). | 🔴 | ⬜ |
| D3 | **SPF / DKIM / DMARC** | Yeni gönderim altyapısına göre güncellenmeli — hem deliverability hem bounce eşleşmesi için. | 🔴 | ⬜ |
| D4 | **Domain + MX hedefi netleştirme** | Kullanılacak kesin gönderim/return-path domain'i ve MX hedefi SmartMessage deliverability ekibiyle teyit edilmeli. | 🔴 | ⬜ |

---

## E. Geçiş / Temizlik

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| E1 | **Oracle: SMPSTORAGE DROP** | Deprecated şema (eski Oracle storage adapter; 2.14.x SeaweedFS kullanır). Veri teyidi + yedek sonrası DROP edilebilir. | 🟡 | ⬜ |
| E2 | **Eski DNS/gönderim kayıtları** | `ileti.migros.com.tr` (eski router/public URL), `migrasrv.migros.com.tr` + varsa eski smp-*/CDN kayıtları güncellensin/silinsin. Bounce/MX geçişiyle (D) koordineli. | 🟡 | ⬜ |

---

## F. Opsiyonel — İhtiyaç halinde yeni sunucular

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| F1 | **SeaweedFS VM** (object storage/CDN → Archive) | K8s DIŞI ayrı dedicated VM. SMP ansible kurar. Portlar: 8333/8888/8080/9333 + SSH 22. | ⚪ | ⬜ |
| F2 | **Apache Spark VM** (batch/CDP → Datapipelines) | K8s DIŞI ayrı dedicated VM. SMP ansible kurar. Portlar: 7077/7078 + SSH 22. Datapipelines ArgoCD app'i kurulu, Spark backend'i gelene kadar suspend. | ⚪ | ⬜ |

---

## Go-live sırası (özet)

1. **A1–A3** kalıcı erişim (operasyonel süreklilik).
2. **B1 → B2 → B4** (LB+IP → DNS → firewall). TLS wildcard cert müşteriden teslim alındı.
3. **C1** VNet DNS TCP/53 düzeltmesi (isim çözümleme sağlığı).
4. **D1–D4** bounce/MX geçişi (gönderim başlamadan önce, eski sistem kapanışıyla koordineli).
5. **E1–E2** temizlik.
6. Login testi `https://smp-app.migrosduyuru.com` → **sign-off**.

_(F opsiyonel; Archive/Datapipelines gerektiğinde.)_

