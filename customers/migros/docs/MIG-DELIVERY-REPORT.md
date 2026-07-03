# SmartMessage Platform — Teslim Raporu · Migros

**Müşteri:** Migros Ticaret A.Ş.
**Ortam:** Azure AKS (managed) — Production
**Sürüm:** SMP 2.14.6
**Tarih:** 2026-07-03
**Durum:** SMP 2.14.6 canlı çalışıyor. Public DNS + wildcard TLS + Azure Load Balancer müşteri aksiyonu olarak beklemektedir (§8).

---

## 1. Yönetici Özeti

SmartMessage Platform (SMP) **2.14.6**, Migros'un **Azure AKS (managed)** ortamına kuruldu ve çalışır durumdadır.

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
| SeaweedFS + Spark | **BEKLEMEDE** — ayrı dedicated VM (10.34.9.x) | SMP ansible kurar; SeaweedFS 8333/8888/8080/9333, Spark 7077/7078 |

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
| Observability (Prometheus + Grafana + Elastic + Jaeger + OTel) | ✅ |
| ArgoCD (GitOps) | ✅ kurulu — Application'lar github egress sonrası (§8.5) |
| **nginx API Gateway** (2 VM, Azure Std LB) | ✅ kuruldu (fail2ban + exporter dahil) |
| SeaweedFS (object storage) · Apache Spark (batch) | ⏳ **BEKLEMEDE** — K8s DIŞI dedicated VM'ye SMP ansible kurar (storage.yml / bigdata.yml); müşteri VM sağlar |

**Aktif SMP modülleri (2.14.6):** Identity, Common, Campaign, Audience, Content Builder, Event Action, Journey Builder, Permission, Recipient Source, **Conversation, Funnel, FlexAPI** (+ ilgili worker'lar).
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
| Router / smartlink | `https://smp-r.migrosduyuru.com` |
| CDN / medya | `https://smp-cdn.migrosduyuru.com` (SeaweedFS gelince) |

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
`*.migrosduyuru.com` — Vault'a seed edildi (`smp/certificates/apgw_tls`, geçerli 2026→2027). Yenilemede Migros CA'sından güncellenir.

### 8.3 Azure Standard Load Balancer + public IP  *(YENİ)*
2 nginx VM (10.33.44.10/11) önüne **Azure Standard LB (L4)** + **public static frontend IP**. Backend pool = :443, health-probe kaynağı `168.63.129.16` NSG'de izinli olmalı. Bu IP §8.1 DNS'in hedefidir. (Keepalived Azure'da çalışmaz.)

### 8.4 Inbound firewall
Internet → Azure LB → nginx: TCP **80, 443** (+ 25/465/587 mail/bounce kullanılırsa).

### 8.5 Outbound egress
- AKS worker → **ghcr.io + pkg-containers.githubusercontent.com : 443** — ✅ açıldı (imaj çekimi).
- **AKS worker → github.com + codeload.github.com : 443**  *(YENİ)* — ArgoCD'nin `smp-helm` git deposunu çekmesi için. Şu an bloklu (403); açılınca GitOps devreye alınır.
- nginx VM → AKS Vault NodePort **30820** — vault-agent cert yenilemesi için (opsiyonel; şu an static cert).

### 8.6 Oracle DBA aksiyonları  *(YENİ)*
- `ALTER USER SMPOTPMANAGER ACCOUNT UNLOCK;` — OTP modülü hesabı kilitli (ORA-28000). Unlock sonrası pod otomatik sağlıklı olur.
- `SMPSTORAGE` şeması **deprecated** (eski Oracle storage adapter; 2.14.x = SeaweedFS) → veri teyidi + yedek sonrası **DROP** edilebilir.

### 8.7 Eski tanımların temizliği
Eski DNS kayıtları silinsin: `ileti.migros.com.tr`, `migrasrv.migros.com.tr` (+ varsa eski smp-*/CDN kayıtları).

### 8.8 Yönetim / test erişimi
- SSH 22: SRE (10.34.9.211) + AKS worker + SmartMessage VPN → data-layer VM'leri + nginx (10.33.44.10/11). ✅ açıldı.
- Gateway'i tarayıcıdan test için SmartMessage VPN → `10.33.44.x` routing (veya iç ağdaki miatssmp02 jump).

### 8.9 Yeni sunucular (opsiyonel, ihtiyaç halinde)
**SeaweedFS** (object storage/CDN) + **Apache Spark** (batch/CDP) — K8s **DIŞI ayrı dedicated VM'lere** SMP ansible ile kurar (`playbooks/storage.yml` + `playbooks/bigdata.yml`; redis/rabbit/mongo ile aynı yöntem). Müşteri bu 2 servis için **AYRI VM** sağlamalı (10.34.9.x). Portlar: **SeaweedFS 8333/8888/8080/9333** (S3/filer/volume/master), **Spark 7077/7078** (master/worker) + SSH 22 (ansible kurulum).

### 8.10 Sign-off & go-live
DNS + TLS + LB doğrulandıktan sonra `https://smp-app.migrosduyuru.com`'dan login testi → sign-off.

---

## 9. Destek Modeli

| Rol | Kontak |
|-----|--------|
| Operatör (gündüz) | Oğuz Küçükbarak `<oguz.kucukbarak@smartmessage.com>` |
| SRE on-call | iLert pager (`#smp-common-prod`) |
| Kanal | Slack `#smp-common-prod` |

---

## 10. Teslim Ekleri (bu paket)

- `MIG-Topology.svg` / `.png` — ağ topolojisi (Migros, Azure AKS)
- `MIG-DELIVERY-REPORT.md` — bu rapor
- `MIG-ACCESS.md` — operatör erişim/işletim referansı
- `MIG-VM-INVENTORY.md` — VM envanteri
- `MIG-NGINX-AZURE-HA.md` — nginx HA (Azure Std LB) tasarımı
- `SMP-Kurulum-On-Gereksinimler.docx` — ön-gereksinim / erişim checklist'i

> Bu doküman Migros Azure AKS kurulumunun teslim durumunu yansıtır (2026-07-03). Sonraki değişikliklerde güncellenir.
