# SmartMessage Platform — Teslim Raporu · Migros

**Müşteri:** Migros Ticaret A.Ş.
**Ortam:** Azure AKS (managed) — Production
**Sürüm:** SMP **2.15.1**
**Tarih:** 2026-07-15
**Durum:** SMP **2.15.1** canlı ve sağlıklı (2.14.7→2.15.0→2.15.1 yükseltildi — tüm SMP servisleri + UI 2.15.1, pod'lar sağlıklı); platform tümüyle **GitOps/ArgoCD ile yönetiliyor**. Go-live için kalan kalemler müşteri aksiyonudur (§8) — başlıcaları: public DNS + Azure LB + TLS, ve gönderim domain'i **bounce (MX) geçişi**. (VNet DNS TCP/53 konusu 2026-07-16 çözüldü.)

---

## 1. Yönetici Özeti

SmartMessage Platform (SMP) **2.15.1**, Migros'un **Azure AKS (managed)** ortamına kuruldu, çalışır ve **sağlıklı** durumdadır (kurulum 2.14.7 ile yapıldı, sonra 2.15.0→2.15.1'e yükseltildi; DB şeması Oracle-uyumu doğrulandı, 2.15.1 kod-only patch ek DDL gerektirmedi). Platformun tamamı artık **ArgoCD (GitOps)** ile yönetilir; tüm SMP bileşenleri (uygulama + AI/ML + observability + secret) Git deposundan otomatik senkronize edilir (dev ortamıyla tam parite).

- **Kubernetes = Azure AKS (managed)** — RKE2/OpenShift değil; küme Azure tarafından yönetilir.
- **Data-layer = müşteri-yönetimli mevcut VM'ler** (Oracle RAC, Redis Sentinel, RabbitMQ, MongoDB). SmartMessage bu servisleri **kurmaz**, yalnız uygulama katmanını ve API Gateway'i yönetir.
- **API Gateway = Azure'da 2 nginx VM** (MIAZRSMP01/02) — önünde Azure Standard LB (keepalived değil).
- **Secret/PKI = küme-içi HashiCorp Vault** (HA Raft).
- **GitOps = ArgoCD** — 18 Application, hepsi Synced/Healthy, auto-sync açık.
- Uygulama modülleri (API + worker), **OTP dahil**, canlı ve sağlıklı.

Go-live için kalan müşteri aksiyonları: **Public DNS, Azure LB + public IP, gönderim domain'i bounce/MX geçişi, ve birkaç kalıcı erişim kalemi** (§8). _(Wildcard TLS cert müşteriden teslim alındı; VNet DNS TCP/53 çözüldü.)_

---

## 2. Ağ Topolojisi

Detaylı görsel: **`MIG-Topology.svg`** / **`MIG-Topology.png`** (bu paketle birlikte).

Trafik akışı (uçtan uca):

```
Internet → Azure Std LB (public IP)  →  nginx Gateway (10.33.44.10/11)
                                            │  TLS terminate (wildcard cert)
                                            │  fail2ban · brotli · reverse-proxy
                                            ▼  https 443 (re-encrypt)
                                     AKS ingress-nginx (10.33.45.11)
                                            │  Host-routing (smp-api/app/r/cdn)
                                            ▼
                          Azure AKS pods (smp-api / smp-worker / smp-ui / smp-router)
                                            │
                                            ▼  data erişimi
                    Müşteri VM'leri: Oracle · Redis · RabbitMQ · MongoDB
```

### 2.1 Subnet / IP Dağılımı

| Katman | Subnet / IP | Not |
|--------|-------------|-----|
| AKS subnet (worker node'ları) | `10.33.45.0/24` | Azure AKS managed |
| AKS ingress LB (webapprouting) | `10.33.45.11` | Host-routing, :443 |
| **nginx API Gateway** | `10.33.44.10 / 10.33.44.11` | MIAZRSMP01 / MIAZRSMP02 (RHEL 9.8) |
| Azure Standard LB (frontend) | **BEKLEMEDE** — public IP tahsis edilecek | DNS hedefi |
| **VNet DNS** | `10.33.5.4 / 10.33.5.5` | *.migros.local çözümlemesi; **TCP/53 sorunu var — §8.5** |
| Oracle RAC | `10.34.85.31 / .32 / .33` (`dbosmartmessage01.migros.local`) | SERVICE_NAME=SMS, 1521 |
| Redis (Sentinel) | `10.34.9.203 / .204 / .205` | mymaster, 6379/26379, non-TLS |
| RabbitMQ (cluster) | `10.34.9.200 / .201 / .202` | vhost smartmessage, 5672/15672 |
| MongoDB (RS) | `10.34.9.206 / .207 / .208` | migroscluster, 27017 |
| SRE / utility VM | `10.34.9.211` (SRE) · `10.34.9.138` (utility) | ansible/yönetim |

---

## 3. Kaynak Özeti

| Bileşen | Adet / Durum |
|---------|--------------|
| Kubernetes | Azure AKS (managed), K8s v1.33 |
| smp-api pod (API katmanı, OTP + AI/ML dahil) | **19** |
| smp-worker pod (worker katmanı) | **18** |
| smp-ui / smp-router pod | 3 / 4 |
| Observability pod (Prometheus/Grafana/Elastic/Kibana/Jaeger/OTel) | **13** |
| Vault (küme-içi HA Raft) | 3 pod |
| Oracle RAC VM | 3 (müşteri-yönetimli) |
| Redis / RabbitMQ / MongoDB VM | 3 + 3 + 3 (müşteri-yönetimli) |
| API Gateway (nginx) VM | 2 (Azure — MIAZRSMP01/02) |
| **ArgoCD Application** | **18 (hepsi Synced/Healthy)** |

---

## 4. Kurulan Platform Servisleri

| Servis | Durum |
|--------|-------|
| Azure AKS (managed) | ✅ canlı |
| SQL = **Oracle RAC** (SERVICE_NAME=SMS) | ✅ müşteri VM |
| Redis Sentinel · RabbitMQ cluster · MongoDB RS | ✅ müşteri VM (bağlı, sağlıklı) |
| HashiCorp Vault (HA Raft, secrets + PKI) | ✅ küme-içi |
| Observability (Prometheus + Grafana + Elasticsearch + Kibana + Jaeger + OTel) | ✅ ES green, tam sağlıklı |
| **ArgoCD (GitOps)** | ✅ **tam canlı** — 18 Application auto-sync; dev paritesi |
| AI/ML katmanı (NLU/Rasa · Ollama · Presidio · Piper TTS) | ✅ ArgoCD-managed |
| İçerik güvenliği (ClamAV) | ✅ |
| **nginx API Gateway** (2 VM, Azure Std LB) | ✅ kuruldu (fail2ban + exporter dahil) |
| SeaweedFS (object storage) · Apache Spark (batch/CDP) | ✅ **CANLI 2026-07-15** — SeaweedFS 10.34.9.119 (S3 8333, s3_default Vault'ta) + Spark 10.34.9.120 (master/worker/history). **CDP Datapipelines 39 CronJob aktif** (smp-helm PR #1514): k8s ssh-trigger → VM systemd; VM timer'ları kapalı (tek scheduler=k8s). Bilinen istisna: semantic-category + content-affinity (Vault/PG erişimi — müşteri fw aksiyonu bekliyor). |

**Aktif SMP modülleri (2.15.1):** Identity, Common, Campaign, Audience, Content Builder, Event Action, Journey Builder, Permission, Recipient Source, Conversation, Funnel, FlexAPI, **OTP** (+ ilgili worker'lar).
**Beklemede:** SMPP; Archive job'ları (destructive — bilinçli suspend, manuel açılır). **Datapipelines CDP batch job'ları 2026-07-15 CANLI** (39 CronJob; account CDP'ye entitle edilince veri işlemeye başlar).

---

## 5. Güvenlik Duruşu

- **API Gateway (nginx):** TLS terminasyonu (wildcard `*.migrosduyuru.com`), **fail2ban (12 davranış-bazlı jail)**, brotli, reverse-proxy → AKS ingress (443 re-encrypt).
- **HA:** Azure Standard LB (L4, health-probe failover) — keepalived Azure'da çalışmaz.
- **Host:** SELinux permissive, firewalld, node_exporter (9100) + nginx_exporter (9113).
- **Secret/PKI:** küme-içi Vault (KV + iki-katman PKI). Uygulama secret'ları Vault'tan **runtime'da** okunur (chart'ta plaintext parola YOK; token external-seed periodic token ile). Wildcard cert Vault'ta.
- **GitOps:** tüm konfigürasyon Git'te; ArgoCD auto-sync + selfHeal → drift otomatik düzelir, elle değişiklik kalıcı olmaz.
- **Image:** ghcr.io/smartmessage'dan private çekim (github-imagepull token).

---

## 6. Uygulama Erişim Uç Noktaları

DNS + TLS + LB tamamlandığında (§8) son kullanıcıya açılır. Tüm trafik gateway'de wildcard TLS ile sonlanır.

| Ne | URL |
|----|-----|
| API (+ `/identity/*`) | `https://smp-api.migrosduyuru.com` |
| Web UI | `https://smp-app.migrosduyuru.com` |
| Router / smartlink | `https://smp-r.migrosduyuru.com` |
| CDN / medya | `https://smp-cdn.migrosduyuru.com` (SeaweedFS canlı — 10.34.9.119) |

### 6.1 Kimlik Doğrulama
OIDC / IdentityServer. Issuer = `http://smp-api.migrosduyuru.com/identity`. (HTTPS front canlı olduğunda `publicAuthority` `https`'e alınacaktır.)

### 6.2 Rate Limit
API Gateway varsayılan: kaynak-IP başına **500 istek/dakika** (talep üzerine ayarlanır).

---

## 7. İzlenebilirlik

| Host grubu | Exporter | Port |
|---|---|---|
| Tüm VM'ler | node_exporter | 9100 |
| nginx (APGW) | nginx_exporter | 9113 |
| Data-layer (Redis/Rabbit/Mongo) | ilgili exporter | 9121 / 15692 / 9216 |

Küme-içi Prometheus/Grafana + Elasticsearch/Kibana (loglar) + Jaeger (trace). Tümü `smp-observability` ns'inde, ArgoCD-managed.

---

## 8. Müşteri Aksiyon Kalemleri (go-live için)

> Ayrıntılı, madde-madde liste ve durum takibi için **`MIG-MUSTERI-AKSIYONLARI.md`** (bu paket). Aşağısı özet.

### 8.1 Public DNS kayıtları
`smp-api` / `smp-app` / `smp-r` / `smp-cdn`.migrosduyuru.com → **48.207.241.193** (Azure LB public frontend IP, §8.3).

### 8.2 Wildcard TLS sertifikası — ✅ TAMAMLANDI
`*.migrosduyuru.com` sertifikası müşteriden **teslim alındı (2026-07-16)**; SmartMessage Vault'a seed eder. **Müşteri aksiyonu kalmadı.**

### 8.3 Azure Standard Load Balancer + public IP
2 nginx VM (10.33.44.10/11) önüne **Azure Standard LB (L4)** + **public static frontend IP = 48.207.241.193** (config için atandı; dış erişim/NSG tanımları — §8.4 — yapılınca dışarıdan açılır). Health-probe kaynağı `168.63.129.16` NSG'de izinli olmalı. Bu IP §8.1 DNS'in hedefidir.

### 8.4 Inbound firewall
Internet → Azure LB → nginx: TCP **80, 443** (+ mail/bounce için **25/587** — §8.6).

### 8.5 VNet DNS — TCP/53  *(✅ ÇÖZÜLDÜ 2026-07-16)*
AKS subnet'inden (10.33.45.0/24) VNet DNS'e (10.33.5.4 **ve** 10.33.5.5) **UDP/53 sağlıklı ve hızlı (<10 ms)**, ancak **DNS-over-TCP yanıtsız**: TCP handshake açılıyor (port 53 erişilebilir) fakat DNS sorgusuna yanıt dönmüyor (time-out). AKS node sağlık kontrolü TCP/53 kullandığından `VnetDNSUnreachable` uyarısı bundan kaynaklanır. **Bir port bloğu değil**; handshake sonrası DNS-over-TCP trafiğini kesen bir katman (firewall/NVA DNS-inspection veya DNS VIP'in TCP'yi yanıtlamaması) araştırılmalı. (Detaylı ölçüm ayrı e-posta zincirinde iletildi.) **2026-07-16 itibarıyla çözüldü — açık konu kalmadı.**

### 8.6 Gönderim domain'i — bounce (MX) geçişi  *(YENİ — eski sistemden geçiş)*
Eski gönderim sisteminden SmartMessage'a geçişte, kampanya **gönderim domain'inin bounce/geri-dönüş analizi** SmartMessage'a taşınmalıdır. Bounce'lar SmartMessage tarafında **SMTP listener** ile toplanır (`smp-campaign-wrk-xsmtplistener`). Gerekli DNS/mail değişiklikleri:
- **MX (return-path/bounce domain)** → SmartMessage inbound MTA endpoint'ine (API Gateway public IP / ayrılan mail endpoint) yönlendirilmeli.
- **Inbound mail portu** (25, gerekirse 587) → gateway → xsmtplistener açılmalı.
- **SPF / DKIM / DMARC** kayıtları yeni gönderim altyapısına göre güncellenmeli (deliverability + bounce eşleşmesi için).
- Kesin domain, MX hedefi ve return-path şeması SmartMessage deliverability ekibiyle netleştirilmeli.

### 8.7 Oracle DBA aksiyonları
- `SMPSTORAGE` şeması **deprecated** (eski Oracle storage adapter; 2.14.x = SeaweedFS) → veri teyidi + yedek sonrası **DROP** edilebilir.
- *(OTP hesabı `SMPOTPMANAGER` kilidi çözüldü — OTP modülü canlı.)*

### 8.8 Eski tanımların temizliği
Eski gönderim/DNS kayıtları güncellensin/silinsin: `ileti.migros.com.tr` (eski router/public URL), `migrasrv.migros.com.tr` (+ varsa eski smp-*/CDN kayıtları). Bounce/MX geçişiyle (§8.6) koordineli yapılmalı.

### 8.9 SeaweedFS + Spark — ✅ KURULDU
Müşteri 2 ayrı VM sağladı, SMP kurdu: **SeaweedFS** `10.34.9.119` (S3/CDN + Archive) + **Apache Spark / CDP** `10.34.9.120` (Datapipelines — 39 CronJob canlı 2026-07-15). **Müşteri aksiyonu kalmadı.**

### 8.10 Kalıcı erişim (operasyonel bağımlılığı kaldırmak için)
- SmartMessage operatörü için **AKS RBAC** (Azure Kubernetes Service Cluster User + gerekli namespace yetkisi) — operasyonel süreklilik için kalıcı erişim.
- SSH 22: SRE + AKS + data-layer VM'leri + nginx (10.33.44.x). ✅ açık.

### 8.11 Sign-off & go-live
DNS + TLS + LB + VNet DNS TCP/53 doğrulandıktan sonra `https://smp-app.migrosduyuru.com`'dan login testi → sign-off.

---

## 9. Destek Modeli

| Rol | Kontak |
|-----|--------|
| Operatör (gündüz) | Oğuz Küçükbarak `<oguz.kucukbarak@smartmessage.com>` |
| SRE on-call | iLert pager |
| Kanal | Slack `#smp-common-prod` |

---

## 10. Teslim Ekleri (bu paket)

- `MIG-Topology.svg` / `.png` — ağ topolojisi (Migros, Azure AKS)
- `MIG-DELIVERY-REPORT.md` — bu rapor (2.15.1)
- `MIG-MUSTERI-AKSIYONLARI.md` — müşteriden beklenen aksiyonlar (madde-madde, durum takipli)

> Bu doküman Migros Azure AKS kurulumunun teslim durumunu yansıtır (2026-07-17, SMP 2.15.1, GitOps/ArgoCD ile yönetilir). Sonraki değişikliklerde güncellenir.
