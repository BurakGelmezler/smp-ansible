# SmartMessage Platform — Teslim Raporu · Migros

**Müşteri:** Migros Ticaret A.Ş.
**Ortam:** Azure AKS (managed) — Production
**Sürüm:** SMP 2.14.7
**Tarih:** 2026-07-03
**Durum:** SMP 2.14.7 canlı çalışıyor. Public DNS + wildcard TLS + Azure Load Balancer müşteri aksiyonu olarak beklemektedir (§8).

---

## 1. Yönetici Özeti

SmartMessage Platform (SMP) **2.14.7**, Migros'un **Azure AKS (managed)** ortamına kuruldu ve çalışır durumdadır.

- **Kubernetes = Azure AKS (managed)** — RKE2/OpenShift değil; küme Azure tarafından yönetilir.
- **Data-layer = müşteri-yönetimli mevcut VM'ler** (Oracle RAC, Redis, RabbitMQ, MongoDB). SmartMessage bu servisleri **kurmaz**, yalnız uygulama katmanını ve API Gateway'i yönetir.
- **API Gateway = Azure'da 2 nginx VM** (MIAZRSMP01/02) — önünde Azure Standard LB (keepalived değil).
- **Secret/PKI = küme-içi HashiCorp Vault** (HA Raft).
- Uygulama modülleri (API + worker) canlı; OTP modülü DBA aksiyonu beklemektedir (§8.6).

Go-live için kalan müşteri aksiyonları: **Public DNS, wildcard TLS sertifikası, Azure Load Balancer + public IP, ve birkaç erişim kalemi** (§8).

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
                    Müşteri VM'leri: Oracle · Redis · RabbitMQ · MongoDB  (+ SeaweedFS/Spark BEKLEMEDE)
```

### 2.1 Subnet / IP Dağılımı

| Katman | Subnet / IP | Not |
|--------|-------------|-----|
| AKS worker node'ları | `10.33.45.7 / .9 / .10 / .12` (10.33.45.0/24) | Azure AKS managed |
| AKS ingress LB (webapprouting) | `10.33.45.11` | Host-routing, :443 |
| **nginx API Gateway** | `10.33.44.10 / 10.33.44.11` | MIAZRSMP01 / MIAZRSMP02 (RHEL 9.8) |
| Azure Standard LB (frontend) | **BEKLEMEDE** — public IP tahsis edilecek | DNS hedefi |
| Oracle RAC | `10.34.85.31 / .32 / .33` (`dbosmartmessage01.migros.local`) | SERVICE_NAME=SMS, 1521 |
| Redis (Sentinel) | `10.34.9.203 / .204 / .205` | mymaster, 6379/26379, non-TLS |
| RabbitMQ (cluster) | `10.34.9.200 / .201 / .202` | vhost smartmessage, 5672/15672 |
| MongoDB (RS) | `10.34.9.206 / .207 / .208` | migroscluster, 27017 |
| SRE / utility VM | `10.34.9.211` (SRE) · `10.34.9.138` (utility) | ansible/yönetim |
| **SeaweedFS** | ✅ **kuruldu** — tek düğüm `10.34.9.119` (miatssmc01); 3-düğüm cluster ileri faz | SMP ansible; 8333/8888/8080/9333 |
| **Apache Spark** | ✅ **kuruldu** — tek düğüm `10.34.9.120` (miatssmc02), master+worker+history; 3-düğüm cluster ileri faz | SMP ansible; 7077/7078 |

---

## 3. Kaynak Özeti

| Bileşen | Adet / Durum |
|---------|--------------|
| Kubernetes | Azure AKS (managed), K8s v1.33 |
| smp-api pod (API katmanı) | **13** (aşağıda) |
| smp-worker pod (worker katmanı) | **18** |
| smp-ui / smp-router pod | 3 / 4 |
| Oracle RAC VM | 3 (müşteri-yönetimli) |
| Redis / RabbitMQ / MongoDB VM | 3 + 3 + 3 (müşteri-yönetimli) |
| API Gateway (nginx) VM | 2 (Azure — MIAZRSMP01/02) |
| Vault (küme-içi HA Raft) | 3 pod |

---

## 4. Kurulan Platform Servisleri

| Servis | Durum |
|--------|-------|
| Azure AKS (managed) | ✅ canlı (RKE2/Cilium/Longhorn/kube-vip **YOK** — managed küme) |
| SQL = **Oracle RAC** (SERVICE_NAME=SMS) | ✅ müşteri VM (PostgreSQL/MSSQL **değil**) |
| Redis Sentinel · RabbitMQ cluster · MongoDB RS | ✅ müşteri VM |
| HashiCorp Vault (HA Raft, secrets + PKI) | ✅ küme-içi, NodePort 30820 |
| Observability — Elasticsearch (3-node, **green**) + Kibana + OTel + Jaeger + heartbeat/synthetics + ES-exporter | ✅ küme-içi (`smp-observability`) — 14/14 pod sağlıklı; ILM retention uygulandı. **Prometheus = Azure Managed** (ama-metrics); self-hosted kube-prometheus/Grafana Azure-managed CRD çakışması nedeniyle **kurulmadı** (Azure managed yeterli) |
| **AI / NLP** — Ollama (LLM) · NLU (Rasa) · Piper (TTS) · Presidio analyzer+anonymizer (PII) | ✅ küme-içi (`smp-api`). **Reranker · Langfuse · Whisper (STT) kurulmadı** — smp-helm chart ağacında yok, ayrı faz |
| **Ses / SIP** — FreeSWITCH · Kamailio · rtpengine · voice-media | ⏳ **KURULMADI (bilinçli ertelendi)** — çalışır teslim **3 Migros/Meta girdisine bağlı**: (1) Meta WhatsApp Business Calling SIP secret'ları (`freeswitch-tls`/`-directory`/`-gateway`), (2) FortiGate SIP 5061 + RTP UDP → mediaNode & public VIP DNS, (3) chart'ın per-müşteri templatize'i. Chart smp-helm'de hazır; girdiler gelince kurulur. Bkz. §8.10 |
| **İçerik güvenliği** — ClamAV | ✅ küme-içi (`smp-content-safety`) — freshclam egress §8.5. spamd/URBL kurulmadı (ayrı faz) |
| ArgoCD (GitOps) | ✅ kurulu — Application'lar github egress sonrası (§8.5) |
| **nginx API Gateway** (2 VM, Azure Std LB) | ✅ kuruldu (fail2ban + exporter dahil) |
| **SeaweedFS** (object storage / CDN) | ✅ **kuruldu** — K8s DIŞI VM `10.34.9.119`, tek düğüm (`storage.yml`); 3-düğüm cluster müşteri 2 ek VM sağlayınca |
| **Apache Spark** (batch / CDP) | ✅ **kuruldu** — K8s DIŞI VM `10.34.9.120`, tek düğüm master+worker+history (`bigdata.yml`); 3-düğüm cluster müşteri 2 ek VM sağlayınca |

**Aktif SMP modülleri (2.14.7):** Identity, Common, Campaign, Audience, Content Builder, Event Action, Journey Builder, Permission, Recipient Source, **Conversation, Funnel, FlexAPI** (+ ilgili worker'lar).
**Kapalı:** OTP (DBA unlock bekliyor — §8.6), SMPP, Archive (SeaweedFS bekliyor), Datapipelines (Spark bekliyor).

---

## 5. Güvenlik Duruşu

- **API Gateway (nginx):** TLS terminasyonu (wildcard `*.migrosduyuru.com`), **fail2ban (12 davranış-bazlı jail)**, brotli, reverse-proxy → AKS ingress (443 re-encrypt).
- **HA:** Azure Standard LB (L4, health-probe failover) — keepalived Azure'da çalışmaz.
- **Host:** SELinux permissive, firewalld, node_exporter (9100) + nginx_exporter (9113).
- **Secret/PKI:** küme-içi Vault (KV + iki-katman PKI), wildcard cert Vault'ta (`smp/certificates/apgw_tls`).
- **Image:** ghcr.io/smartmessage'dan private çekim (github-imagepull token).

---

## 6. Uygulama Erişim Uç Noktaları

DNS + TLS + LB tamamlandığında (§8) son kullanıcıya açılır. Tüm trafik gateway'de wildcard TLS ile sonlanır.

| Ne | URL |
|----|-----|
| API (+ `/identity/*`) | `https://smp-api.migrosduyuru.com` |
| Web UI | `https://smp-app.migrosduyuru.com` |
| Router | `https://smp-r.migrosduyuru.com` |
| CDN | `https://smp-cdn.migrosduyuru.com` |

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

Küme-içi Prometheus/Grafana; scrape config `smp-observability` ns'inde.

---

## 8. Müşteri Aksiyon Kalemleri (go-live için)

> Aşağıdaki kalemler tamamlanınca sistem dış dünyaya açılıp go-live yapılabilir.

### 8.1 Public DNS kayıtları
`smp-api` / `smp-app` / `smp-r` / `smp-cdn`.migrosduyuru.com → **Azure LB public frontend IP** (§8.3).

### 8.2 Wildcard TLS sertifikası
`*.migrosduyuru.com` — **CA-imzalı sertifika bekleniyor.** Şu an Vault'ta (`smp/certificates/apgw_tls`) geçici **self-signed** sertifika var (public tarayıcı güveni için yeterli değil). Migros CA'sından imzalı wildcard sertifika (cert + private key + zincir) hazır olduğunda **bu paketteki `upload-apgw-cert.sh`** (kullanım: `OKUBENI.md`) ile doğrudan Vault'a yüklenir — Migros host'undan `TCP 30820` erişimi + SmartMessage'ın ayrı güvenli kanaldan ilettiği `VAULT_ADDR`/`VAULT_TOKEN` gerekir. Yükleme sonrası nginx ~30 sn'de sertifikayı kesintisiz devreye alır (yenilemede aynı script tekrar).

### 8.3 Azure Standard Load Balancer + public IP  *(YENİ)*
2 nginx VM (10.33.44.10/11) önüne **Azure Standard LB (L4)** + **public static frontend IP**. Backend pool = :443, health-probe kaynağı `168.63.129.16` NSG'de izinli olmalı. Bu IP §8.1 DNS'in hedefidir. (Keepalived Azure'da çalışmaz.)

### 8.4 Inbound firewall
Internet → Azure LB → nginx: TCP **80, 443, 25, 465, 587** (80/443 web; **25/465/587 SMTP** — mail gönderimi + bounce/NDR alımı; ayrı mailbox gerekmez).

### 8.5 Outbound egress (bloklu kalemler açılmalı)
- AKS → **ghcr.io + pkg-containers.githubusercontent.com : 443** — ✅ açıldı (imaj çekimi).
- **AKS → github.com + codeload.github.com : 443** — ArgoCD (GitOps) `smp-helm` git deposunu çeker. **Bloklu (403)** → açılınca GitOps devreye alınır.
- **Tüm data-layer VM'leri (Oracle/Redis/RabbitMQ/MongoDB) + nginx VM'leri (+ gelecek SeaweedFS/Spark) → ghcr.io + pkg-containers.githubusercontent.com : 443** — VM'lerin container imaj/artefakt (oras) çekmesi. **Bloklu** (şu an pod üzerinden indirip scp ile aktarıyoruz).
- **AKS → hooks.slack.com : 443** — ArgoCD / alert bildirim webhook'ları. **Bloklu.**
- **AKS → database.clamav.net + *.clamav.net : 443/80** — ClamAV antivirüs (freshclam) imza güncellemesi. **Bloklu.**
- **AKS (CDP / datapipelines) → data.gdeltproject.org : 80** — GDELT olay verisi (`http://data.gdeltproject.org/events/YYYYMMDD.export.CSV.zip`) periyodik indirme (CDP feed). Datapipelines aktifleşince gerekir. **Bloklu.**
- **AKS (Prometheus / smp-observability) → VM'ler : node_exporter 9100 (tüm VM'ler) · nginx_exporter 9113 (nginx) · 9121 / 15692 / 9216 (redis / rabbit / mongo)** — küme-içi Prometheus scrape için; **kapalıysa açılmalı**.
- **AKS (Vault pod) → AWS KMS (`kms.<bölge>.amazonaws.com`) : 443** — Vault **auto-unseal** (awskms seal). KMS erişimi olmadığından şu an geçici **Shamir** (manuel/init-key unseal) kullanılıyor; bu erişim açılınca KMS auto-unseal'e geçilir (pod restart'ta Vault otomatik açılır, manuel unseal gerekmez). Bölge/kesin FQDN SmartMessage tarafından iletilecektir. **Bloklu.**
- nginx VM → AKS Vault NodePort **30820** — vault-agent cert yenilemesi (opsiyonel; şu an static cert).

### 8.6 Oracle DBA aksiyonları  *(YENİ)*
- **`ALTER USER SMPOTPMANAGER IDENTIFIED BY "<diğer SMP* kullanıcılarıyla aynı ortak parola>" ACCOUNT UNLOCK;`** — OTP hesabı kilitli (ORA-28000). Uygulama tüm Oracle servisleri için **ortak parolayı** (`sql_default`, config-adına göre) kullanıyor; `SMPOTPMANAGER`'da farklı/eski bir parola kaldığından pod her denemede başarısız olup `FAILED_LOGIN_ATTEMPTS` dolarak hesabı **anında tekrar kilitliyor**. Bu yüzden **sadece `UNLOCK` yetmez** — parolayı diğer servislerle aynı ortak değere **resetleyip** unlock edin (tek komut). Diğer SMP* kullanıcıları bu parolayla sorunsuz çalışıyor (parola doğrulaması bu yüzden onlarla teyitli).
- `SMPSTORAGE` şeması **deprecated** (eski Oracle storage adapter; 2.14.x = SeaweedFS), **içinde veri yok** → **DROP** edilebilir.

### 8.7 Eski tanımların temizliği
Eski DNS kayıtları silinsin: `ileti.migros.com.tr`, `migrasrv.migros.com.tr` (+ varsa eski smp-*/CDN kayıtları).

### 8.8 Yönetim / test erişimi
- SSH 22: SRE (10.34.9.211) + AKS worker + SmartMessage VPN → data-layer VM'leri + nginx (10.33.44.10/11). ✅ açıldı.
- Gateway'i tarayıcıdan test için SmartMessage VPN → `10.33.44.x` routing (veya iç ağdaki miatssmp02 jump).

### 8.9 Yeni sunucular — SeaweedFS + Spark  *(tek düğüm kuruldu)*
**SeaweedFS** (object storage/CDN) `10.34.9.119` + **Apache Spark** (batch/CDP) `10.34.9.120` — K8s **DIŞI dedicated VM'lere** SMP ansible ile **tek düğüm** olarak kuruldu ve çalışıyor (`playbooks/storage.yml` + `playbooks/bigdata.yml`; ghcr air-gap pod-proxy ile artefakt aktarımı). **3 düğümlü HA cluster**'a geçiş, müşteri her servis için **2'şer ek VM** sağlayınca yapılır. Portlar: **SeaweedFS 8333/8888/8080/9333** (S3/filer/volume/master), **Spark 7077/7078** (master/worker) + SSH 22. Archive + Datapipelines modülleri tek düğümle çalışır; HA için ek VM'ler beklenir.

### 8.10 Ses / SIP — WhatsApp Business Calling voice  *(BEKLENİYOR)*
Voice stack (FreeSWITCH media + Kamailio SIP proxy + rtpengine SBC + voice-media WebDAV) chart olarak `smp-helm/smp-voice`'de hazırdır ancak **Migros'a KURULMADI** — çalışır teslim 3 girdiye bağlı olduğundan bilinçli olarak ertelendi (girdiler tamamlanınca kurulur):
1. **Meta WhatsApp Business Calling SIP secret'ları** (Vault/VSO ile; **asla commit edilmez**): `freeswitch-tls` (`agent.pem` = `*.migrosduyuru.com`/`*.aka.sm` cert+key), `freeswitch-directory` (WA numarası XML'i + **Meta üretimi SIP parolası**), `freeswitch-gateway` (`meta.xml` → `wa.meta.vc:5061` + Meta SIP parolası). Bu değerler **Meta WA Business hesabından** alınır.
2. **Ağ (Migros network / FortiGate)**: harici **5061/TCP** + **RTP UDP port aralığı** doğrudan `mediaNode`'a; `network.sipHostname` **A kaydı → public VIP**.
3. **Chart per-müşteri templatize**: `smp-voice/templates/resources.yaml` şu an dev'den "captured-from-live" (node + imaj hardcoded); migros'a AKS node + ghcr-mirror imaj + `github-imagepull` için values-driven hâle getirilmeli. SBC config Meta'ya karşı **prod öncesi yeniden test** edilmeli.

Bu üçü tamamlanana kadar voice pod'ları başlatılmaz; sesli OTP/kampanya kapalı kalır.

### 8.11 Birlikte planlanacak
- **Bounce / NDR analizi** — bounce e-postaları doğrudan **SMTP ile karşılanır** (§8.4 inbound 25/465/587 açılınca; ayrı mailbox gerekmez). Deliverability akışı birlikte doğrulanır.
- **Engage → SMP 2.14.7 geçişi** — mevcut sistemden (Engage) veri (kişi / kampanya / şablon) geçişi + cutover planı birlikte çıkarılır.

### 8.12 Sign-off & go-live
DNS + TLS + LB doğrulandıktan sonra `https://smp-app.migrosduyuru.com`'dan login testi → sign-off.

---

## 9. Teslim Ekleri (bu paket)

- `MIG-DELIVERY-REPORT.md` — bu rapor
- `MIG-Topology.svg` / `.png` — ağ topolojisi (Migros, Azure AKS)
- `upload-apgw-cert.sh` + `OKUBENI.md` — wildcard TLS sertifikasını Vault'a yükleme aracı (§8.2)

> Bu doküman Migros Azure AKS kurulumunun teslim durumunu yansıtır (güncelleme 2026-07-06: Observability + AI/NLP + ClamAV küme-içi kuruldu; SeaweedFS + Spark tek düğüm kuruldu; Ses/SIP §8.10 girdilerine bağlı). Sonraki değişikliklerde güncellenir.
