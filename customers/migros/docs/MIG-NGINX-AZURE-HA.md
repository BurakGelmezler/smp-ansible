# Migros — Azure'da nginx API Gateway HA (keepalived YERİNE)

> **Özet:** Azure'da 2 nginx VM için keepalived/VRRP **çalışmaz**. HA = **Azure Standard Load Balancer (L4 passthrough)**. nginx katmanı (TLS + brotli + fail2ban) aynen kalır; LB sadece VIP + sağlık-bazlı failover yapar.
> Durum: **nginx VM'leri Azure'da KURULDU (2026-07-03)** — MIAZRSMP01 `10.33.44.10` · MIAZRSMP02 `10.33.44.11` (Azure private 10.33.44.x). Sıradaki: Azure Std LB (frontend public IP + backend pool) + SSH açılışı + wildcard cert seed.

---

## 1. Sorun — neden keepalived olmuyor?

Klasik on-prem yöntem: 2 nginx + keepalived (VRRP) ile paylaşılan **VIP**; aktif node VIP'i taşır, düşerse diğeri devralır. **Azure'da bu yöntem çalışmaz:**

- Azure SDN **L3** tabanlıdır; **L2 broadcast/multicast yoktur** → VRRP advertisement (multicast `224.0.0.18`) iletilmez.
- **Gratuitous ARP bloklu** → failover anında VIP'in MAC'ini duyuramazsın; switch/host ARP tablosu güncellenmez.
- Bir VM'e ikinci (VIP) IP'yi kendi kendine atayıp ARP ile sahiplenmek Azure'da **geçersiz** (IP, NIC'e Azure tarafında atanmalı).
- Sonuç: VIP failover gerçekleşmez → trafik tek node'a sabit kalır ya da tamamen kopar.

> Kısaca: keepalived L2 hilelerine dayanır; Azure L2'yi vermez.

---

## 2. Çözüm — Azure Standard Load Balancer (L4)

nginx **değişmez**: TLS terminasyonu, brotli, fail2ban, `proxy_pass → AKS ingress (10.33.45.11)` hepsi nginx'te kalır. LB **uygulama LB'si değil**, sadece L4 (TCP) geçiş + VIP + health-probe failover.

### Tasarım

| Bileşen | Değer / Seçim |
|---|---|
| **SKU** | **Standard** (Basic DEĞİL — Basic Load Balancer 30 Eylül 2025'te emekli oldu; zone-redundancy, HTTPS probe, Azure Monitor metrikleri ve SLA Standard'da) |
| **Frontend IP** | Public **static** IP (internet → nginx). DNS `smp-*.migrosduyuru.com` bu IP'ye A kaydı |
| **Backend pool** | 2 nginx VM NIC'i — **MIAZRSMP01 `10.33.44.10` + MIAZRSMP02 `10.33.44.11`** — ileride 2 farklı **Availability Zone**'a koy |
| **Health probe** | Tercihen nginx üzerinde lokal cevap veren HTTP/HTTPS `GET /healthz` (örn. `:80` veya `:443`); minimum seçenek TCP **443**. interval 5s, unhealthy threshold 2 |
| **LB kuralları** | `80→80`, `443→443` (+ `25/465/587` SMTP/bounce kullanılıyorsa). Floating IP: kapalı (default) |
| **Session persistence** | **Client IP (2-tuple)** önerilir (OIDC/login akışı tutarlılığı için); gerekmezse None |
| **Outbound (SNAT)** | nginx → AKS ingress + Vault + AWS KMS egress için **NAT Gateway** öner (SNAT port tükenmesini önler) |

### NSG kuralları (KRİTİK)

- **Inbound:** internet → backend nginx: TCP `80, 443` (web) (+ `25, 465, 587` mail/bounce ise).
- **Azure health-probe kaynağı `168.63.129.16`** backend nginx'e **mutlaka izinli** olmalı. NSG'de tercihen `AzureLoadBalancer` service tag, VM local firewall'da gerekirse `168.63.129.16` kullan. İzin yoksa probe fail → tüm pool "down" görünür, trafik kesilir.
- **Outbound:** nginx → AKS ingress `10.33.45.11:80/443`, nginx → Vault NodePort `30820`, nginx → AWS KMS (Vault auto-unseal egress).

### Failover davranışı

- Probe bir nginx'i unhealthy görürse → o node yeni bağlantılar için pool'dan çıkarılır, trafik sağlam node'a akar (saniyeler içinde).
- nginx **stateless** reverse-proxy → uygulama session'ı backend/client token-cookie modelinde korunur; ancak tamamen çöken VM/nginx üzerindeki mevcut TCP bağlantıları kopabilir ve client yeniden bağlanır.
- Her iki node sağlamken trafik dağıtılır (aktif-aktif) — keepalived'in aktif-pasifinden daha iyi.

---

## 3. Alternatif — Azure Application Gateway (L7) → bu senaryoda ÖNERİLMEZ

- TLS **App Gateway'de** terminate olur → nginx'in TLS + brotli + fail2ban katmanı devre dışı kalır ya da çift TLS olur.
- WAF + path-based routing ister; bizde nginx zaten reverse-proxy/TLS yapıyor → gereksiz karmaşıklık + ek maliyet.
- Sadece **L7 WAF zorunluluğu** varsa düşünülür. Aksi halde L4 Std LB yeterli ve temiz.

---

## 4. Karşılaştırma

| | keepalived (VRRP) | **Azure Std LB (L4)** | App Gateway (L7) |
|---|:---:|:---:|:---:|
| Azure'da çalışır | ❌ | ✅ | ✅ |
| nginx TLS/brotli/fail2ban korunur | ✅ | ✅ | ❌ (AppGw terminate eder) |
| VIP failover | (çalışmaz) | ✅ probe-bazlı | ✅ |
| Aktif-aktif | hayır | ✅ | ✅ |
| Karmaşıklık / maliyet | — | **düşük** | yüksek |
| **Karar** | ✖ kullanma | **✅ BU** | ✖ (gerekmedikçe) |

---

## 5. Kurulum adımları (özet)

1. **Standard Public LB** oluştur → static public frontend IP al.
2. **Backend pool** = 2 nginx VM (mümkünse 2 farklı AZ).
3. **Health probe**: tercihen HTTP/HTTPS `/healthz`; minimum TCP 443.
4. **LB rule**: 80 + 443 (+ SMTP portları gerekiyorsa).
5. **NSG**: frontend portları (internet→nginx) + `AzureLoadBalancer` service tag / `168.63.129.16` (probe) + outbound (ingress/Vault/KMS).
6. **DNS**: `smp-api / smp-app / smp-r / smp-cdn.migrosduyuru.com` → LB frontend public IP (A kaydı).
7. **nginx config**: aynen kalır (TLS terminasyonu + brotli + fail2ban + `proxy_pass` → `10.33.45.11`, Host-map). DEĞİŞMEZ.
8. **Test**: bir nginx'i durdur → probe unhealthy → yeni trafik diğerine akar; mevcut kopan TCP bağlantıları client retry ile toparlanır. Sonra geri al → pool'a döner.

---

## 6. Notlar

- **Zone-redundancy:** 2 nginx'i 2 AZ'ye dağıt → zone-bazlı dayanıklılık.
- **Probe sinyali:** TCP 443 sadece portun açık olduğunu kanıtlar; `/healthz` nginx worker/config/disk/cert gibi lokal sağlığı temsil edecek şekilde tasarlanırsa failover kararı daha doğru olur.
- **SNAT port tükenmesi:** çok sayıda outbound bağlantıda klasik LB SNAT yetmeyebilir → **NAT Gateway** ekle.
- **Mevcut hazırlık taşınabilir:** on-prem prototipindeki nginx 1.24 + brotli modülü + fail2ban (12 jail) + apgw cert-upload (Vault) + reverse-proxy config **aynen Azure VM'lere uygulanır** — sadece VIP/HA mekanizması keepalived'den Azure Std LB'ye değişir.
- **Cert:** wildcard `*.migrosduyuru.com` TLS nginx'te (Vault `smp/certificates/apgw_tls` üzerinden) — LB L4 passthrough olduğu için TLS hâlâ nginx'te biter.

---
*SmartMessage Platform — Migros API Gateway / Azure HA · 2026-06-30*
