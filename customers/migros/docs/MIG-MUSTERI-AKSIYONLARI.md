# Migros SMP — Müşteriden Beklenen Aksiyonlar

**Sürüm:** SMP 2.15.2 · Azure AKS (managed) · **Tarih:** 2026-07-18
**Platform durumu:** Kuruldu, **2.15.2'ye yükseltildi**, sağlıklı, tümüyle ArgoCD/GitOps ile yönetiliyor — **24/24 ArgoCD uygulaması Synced + Healthy**, 192 pod Running. Aşağıdaki kalemler **müşteri (Migros) tarafında** tamamlanınca go-live yapılabilir.

**2026-07-18'de SmartMessage tarafında tamamlananlar** (müşteri aksiyonu gerektirmez):
HAProxy · KEDA (autoscaling) · spamd (spam skorlama) · data-layer exporter'ları
(node/mongodb/redis + RabbitMQ prometheus plugin, 9 VM) · data-layer alarm kuralları ·
dashboard temizliği. Bunların **veri üretmesi H0'a bağlı** (aşağıda).

> Öncelik: 🔴 go-live blokeri · 🟠 aktif açık konu · 🟡 geçiş/temizlik · ⚪ opsiyonel
> Durum: ⬜ bekliyor · 🔄 devam ediyor · ✅ tamam

---

## A. Erişim (kalıcı, operasyonel süreklilik)

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| A1 | **Kalıcı VPN kullanıcısı** (SmartMessage operatörü Oğuz Küçükbarak) | Şu an cluster erişimi Migros tarafındaki bir kullanıcının SMS-OTP'sine bağımlı. Oğuz'a **ayrı VPN hesabı** açılmalı. | 🔴 | ⬜ |
| A2 | **Azure tenant guest** | `oguz.kucukbarak@smartmessage.com` Migros tenant'ına kalıcı guest üye. | 🔴 | 🔄 (geçici var) |
| A3 | **AKS RBAC** | Azure Kubernetes Service Cluster User + gerekli namespace yetkisi. | 🔴 | 🔄 |
| A4 | SSH 22 — SRE + AKS + data-layer VM + nginx (10.33.44.x) | Yönetim/işletim erişimi. | — | ✅ |

---

## B. Ağ / DNS / TLS — Go-live blokerleri

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| B1 | **Azure Standard LB + public IP** | 2 nginx VM (10.33.44.10/11) önüne Azure Std LB (L4) + **static public frontend IP**. Health-probe kaynağı **168.63.129.16** NSG'de izinli olmalı. (Keepalived Azure'da çalışmaz.) | 🔴 | ⬜ |
| B2 | **Public DNS kayıtları** | `smp-api` · `smp-app` · `smp-r` · `smp-cdn`.migrosduyuru.com → **B1 public IP**. | 🔴 | ⬜ |
| B3 | **Wildcard TLS** `*.migrosduyuru.com` | Vault'a seed edildi (mevcut). Yenilemede Migros CA'sından güncellenecek. | 🟠 | ✅ (mevcut) / 🔄 (yenileme) |
| B4 | **Inbound firewall** | Internet → Azure LB → nginx: TCP **80, 443** (+ mail için **25/587** — bkz. D). | 🔴 | ⬜ |

---

## C. Aktif açık konu — VNet DNS TCP/53

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| C1 | **VNet DNS TCP/53 erişimi** | AKS subnet'inden (10.33.45.0/24) VNet DNS'e (**10.33.5.4 ve 10.33.5.5**) UDP/53 sağlıklı ve hızlı (<10 ms), ama **DNS-over-TCP yanıtsız**: TCP handshake açılıyor (port erişilebilir) fakat DNS sorgusuna yanıt gelmiyor (time-out). AKS node sağlık kontrolü TCP/53 kullandığından **VnetDNSUnreachable** uyarısı çıkıyor. Bir port bloğu **değil** — handshake sonrası DNS-over-TCP trafiğini kesen katman (firewall/NVA DNS-inspection ya da DNS VIP'in TCP'yi yanıtlamaması) araştırılmalı. Doğrulama: DNS sunucu tarafındaki bir makineden `dig +tcp @10.33.5.4 dbosmartmessage01.migros.local`. | 🟠 | 🔄 (e-posta zincirinde) |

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

## F. Ek sunucular — ✅ TAMAMLANDI (aksiyon gerekmiyor)

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| F1 | **SeaweedFS VM** (object storage/CDN → Archive) | `10.34.9.119` (miatssmc01) — kuruldu ve çalışıyor (8333 doğrulandı). | ⚪ | ✅ |
| F2 | **Apache Spark VM** (batch/CDP → Datapipelines) | `10.34.9.120` (miatssmc02) — kuruldu, CDP Datapipelines canlı. | ⚪ | ✅ |

> ⚠ Bu iki VM'de **ghcr.io egress kapalı** — bkz. **H0b**. Diğer 9 data-layer VM'inde açık.

---


## G. Egress — Outbound SSL deep-inspection istisnası (opsiyonel)

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| G1 | **FortiGate SSL-inspection bypass — `hooks.slack.com`** | AKS egress (pod 10.244.0.0/16 / node 10.33.45.0/24) → `hooks.slack.com:443`. FortiGate deep-inspection bu outbound TLS'i intercept ediyor: sunulan sertifika Migros iç CA'sı (`O=Fortinet, CN=FGV16VTM22000003`) ile imzalı ve partial-chain → SMP servislerinin **Slack hata-bildirim log kanalı** `PartialChain` TLS hatası veriyor. **İşlevsel etki yok** — servisler normal çalışır, yalnızca Slack'e hata bildirimi gitmez ve pod loglarında gürültü oluşur. `hooks.slack.com` (ghcr.io gibi) SSL-inspection **exempt** listesine eklenirse dev ortamıyla tam parite sağlanır. **Alternatif:** Slack log kanalı kapatılabilir — hata görünürlüğü zaten in-cluster **Kibana** (app logları) + **Grafana/Loki** (nginx logları) ile mevcut. | 🟡 | ⬜ |


## H. İç erişim — SSL-VPN → AKS node subnet (izleme arayüzleri)

SmartMessage operatörleri Migros SSL-VPN ile bağlanıp izleme arayüzlerine (Grafana/Prometheus) erişemiyor. **Rota mevcut** (`10.33.45.0/25 → SSL-VPN gateway 10.60.109.109`), ancak **10.33.45.0/24 üzerindeki tüm TCP portları VPN istemcisinden drop ediliyor** (32080/31777/443/22/30443 dahil hiçbiri açılmıyor). Platform tarafı sağlıklı: Grafana pod 3/3 Running, NodePort 32080 ayakta, cluster içinden `http://10.33.45.9:32080/login` → **HTTP 200** (üç node IP'sinde de). Yani tek eksik firewall izni. *(kubectl'in çalışması yanıltmasın — o Azure **Private Link** ile API server'a gider, node subnet'ini kullanmaz.)*

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| H0 | **AKS → data-layer exporter portları** | **Kaynak:** AKS pod/node (`10.244.0.0/16` + `10.33.45.0/24`) → **Hedef:** `10.34.9.200-208` → TCP **9100** (node), **9216** (mongodb), **9121** (redis), **15692** (rabbitmq prometheus plugin). Exporter'lar 2026-07-18'de kuruldu ve VM'lerde **çalışıyor** (`systemctl is-active` = active, VM'in kendi üstünden `curl localhost:9100/metrics` = **200**), host firewalld `inactive`+`disabled` — yani **tek eksik ağ firewall izni**. Açılmadan Grafana'daki MongoDB / Redis / RabbitMQ / Host-Disk / Data-Layer-Overview dashboard'ları **boş kalır** ve `smp-data-layer-rules` alarmları (`RabbitMQNodeDown` vb.) asılı kalır. Şu an cluster'dan 24 Prometheus hedefi **DOWN** görünüyor. | 🔴 | ⬜ |
| H0b | **SeaweedFS + Spark VM → ghcr.io** | `10.34.9.119` (SeaweedFS) ve `10.34.9.120` (Spark) → **ghcr.io:443** + `pkg-containers.githubusercontent.com:443`. Bu iki VM'de ghcr egress **kapalı** (`curl: (28) Connection timed out` — 2026-07-18 test edildi); diğer 9 data-layer VM'inde **açık**. Bu yüzden node_exporter bu ikisine kurulamadı. (E2 ile aynı istek — Spark için zaten talep edilmişti, SeaweedFS de eklenmeli.) | 🟠 | ⬜ |
| H1 | **VPN → Grafana / Prometheus** | Kaynak: SSL-VPN istemci havuzu (gateway **10.60.109.109**) → Hedef: **10.33.45.0/24** (AKS node subnet) → TCP **32080** (Grafana), **31777** (Prometheus). İzleme/dashboard ve nginx log (Loki) erişimi için. | 🔴 | ⬜ |
| H2 | (Opsiyonel) **VPN → ingress NodePort** | Aynı kaynak → 10.33.45.0/24 TCP **30443**. Platform arayüzüne node üzerinden doğrudan erişim (sorun giderme). | 🟡 | ⬜ |
| H3 | (Opsiyonel) **VPN → nginx / data-layer rotaları** | `10.33.44.10/11` (nginx) ve `10.34.9.x` (SeaweedFS 8888, Mongo/Redis/Rabbit) VPN'de **route bile edilmiyor** (yalnız tekil host rotaları var: 10.33.44.37/38, 10.34.9.13/14/15). Operasyonel sorun gidermede gerekirse rota + izin eklenmeli. | ⚪ | ⬜ |

---

## I. CDP Datapipelines — firewall aksiyonları

| # | Kalem | Detay | Öncelik | Durum |
|---|-------|-------|---------|-------|
| I1 | **Spark VM → AKS Vault NodePort** | `10.34.9.120` → `10.33.45.0/24` TCP **30820** (Vault KV). `cdp-semantic-category` + `cdp-content-affinity` job'larının Vault secret lookup'ı için. Açılmazsa bu 2 job çalışmaz (diğer 37 CDP job'u etkilenmez). | 🟡 | ⬜ |
| I2 | **Spark VM → ghcr.io HTTPS** | `10.34.9.120` → ghcr.io:443. **H0b ile aynı istek** — orada node_exporter kurulumu için de gerekli olduğu tespit edildi (2026-07-18), bu yüzden artık "opsiyonel" değil. | 🟠 | ⬜ |

_(Eskiden bu bölüm de "E" harfliydi — temizlik bölümüyle çakışıyordu, "I" olarak ayrıldı.)_

---

## Go-live sırası (özet)

1. **A1–A3** kalıcı erişim (operasyonel süreklilik).
2. **B1 → B2 → B4 → B3** (LB+IP → DNS → firewall → TLS doğrulama).
3. **C1** VNet DNS TCP/53 düzeltmesi (isim çözümleme sağlığı).
4. **D1–D4** bounce/MX geçişi (gönderim başlamadan önce, eski sistem kapanışıyla koordineli).
5. **E1–E2** temizlik.
6. Login testi `https://smp-app.migrosduyuru.com` → **sign-off**.

**İzleme (go-live'dan bağımsız, paralel yürüyebilir):** **H0** → **H1** → H0b/I2.
H0 açılmadan Grafana'daki data-layer dashboard'ları boş kalır; H1 açılmadan
SmartMessage operatörleri Grafana'ya VPN üzerinden erişemez.
