# ZRH Commercial / Capacity Plan

**Version:** 1.0 | **Tarih:** 2026-04-22 | **Ortam:** PROD | **Customer:** Zurich | **DC:** Bulutistan (Y)

> **Kaynak:** `CloudServ HIZMET SÖZLEŞMESİ V7.0 — 25.09.2025, Ek-1 §6 Ticari Koşullar` (12 ay taahhütlü, imza 2026-04-06).
> **Kapsam:** CloudServ sözleşmesinin ticari koşulları, kaynak tahsisi, kalan kapasite, SLA/ceza yapısı ve genişleme kararları.
> **Erişim:** Commercial / finans / yönetim ekibi. VM-level operasyonel detay için `ZRH-VM-INVENTORY-v2.0.md`'ye bakınız.

---

## 1. Fatura Modeli

**Hibrit:** tahsis edilen kapasite **sabit aylık** ücretlendirilir (kullanım bağımsız); tahsis aşılırsa ek kullanım Ek-1 birim fiyatlarından ayrıca faturalanır.

- Ana Sözleşme §3.2.2: "sabit paket ile taahhütlü kapasite dışında ek kullanım EK1'de yer alan birim fiyatlar üzerinden hesaplanarak faturalar"
- Ek-1 §6.1: "Proje paket fiyatı Private Cloud teklifinde belirtilen bedeldir"

---

## 2. PROD (Private Cloud) — ₺163.000/ay

| Kalem | Birim (₺) | Tahsis | Kullanılan | Kalan | Doluluk | Overflow |
|---|---|---|---|---|---|---|
| Intel CPU (core) | 80,37 | 304 | 244 | 60 | %80 | ₺80,37/core-ay |
| Intel RAM (GB) | 36,72 | 1.012 | 896 | 116 | %89 | ₺36,72/GB-ay |
| Intel Disk (GB) | 1,50 | 12.987 | ~5.540 | ~7.447 | %43 | ₺1,50/GB-ay |
| Yedekleme (GB) | 0,33 | 15.714 | TBD | — | — | ₺0,33/GB-ay |
| Monitoring (VM) | 214,33 | 25 | 24 | 1 | %96 | ₺214,33/VM-ay |
| Sanallaştırma Yönetim (VM) | 214,33 | 25 | 24 | 1 | %96 | ₺214,33/VM-ay |
| Forti FW | 187,54 | 25 | 25 | 0 | %100 | ₺187,54 |
| Forti FW — HA | 187,54 | 25 | 25 | 0 | %100 | ₺187,54 |
| Datacenter Erişim (Mbps) | 64,30 | 1.000 | TBD | — | — | ₺64,30/Mbps-ay |
| Citrix LB (0–100 Mbps) | 3.375,00 | 10 | TBD | — | — | ₺3.375 |
| DDoS | 32,15 | 1.000 | TBD | — | — | ₺32,15 |
| /26 IP bloğu | 2.747,39 | 1 | 1 | 0 | %100 | ₺2.747,39 |

---

## 3. DRC (Pasif Disaster Recovery) — ₺63.000/ay

| Kalem | Birim (₺) | Tahsis |
|---|---|---|
| Intel CPU (core) | 36,17 | 304 |
| Intel RAM (GB) | 16,52 | 1.012 |
| Intel Disk (GB) | 1,50 | 12.987 |
| Forti FW | 187,54 | 25 |
| Veeam Replikasyon Yönetim | 202,50 | 25 |
| Veeam Backup & Replication Std | 607,50 | 25 |
| Datacenter Internet (Mbps) | 64,30 | 100 |
| Citrix LB (0–100 Mbps) | 3.375,00 | 1 |
| DDoS | 32,15 | 100 |
| Public IP Blok /30 (4 IP) | 32,40 | 1 |

---

## 4. Toplam

| Metrik | Tutar (KDV Hariç) |
|---|---|
| PROD aylık | ₺163.000 |
| DRC aylık | ₺63.000 |
| Toplam aylık | ₺226.000 |
| Yıllık (12 ay) | ₺2.712.000 |
| İlk ay ücretsiz (Ek-1 §6.3) | −₺226.000 |
| Net 12 ay (KDV hariç) | ₺2.486.000 |

---

## 5. Ticari Koşullar Özeti

| Konu | Değer | Kaynak |
|---|---|---|
| Taahhüt süresi | 12 ay | Ek-1 §6.2 |
| Erken fesih | Kalan ayların tamamı fatura | Ek-1 §6.2 |
| Fiyat güncelleme | Yıllık 1 kez, Kasım–Kasım, (TÜFE+ÜFE)/2 | Ek-1 §6.4 |
| İlk ay indirimi | 1 ay ücretsiz | Ek-1 §6.3 |
| KDV | Hariç (fatura tarihindeki cari KDV) | Ana Sözleşme §3.1.1.i |
| Döviz | TL (USD opsiyonu var — Ziraat/Akbank USD IBAN) | Ana Sözleşme §3.2.1 |
| Ödeme süresi | 14 gün (Ana Söz.) / 15 gün (Protokol §5) | — |
| Gecikme faizi (TL) | TCMB temerrüt faizi (Türk Ticaret K. 1530/7) | Ana Söz. §3.2.3 |
| Gecikme faizi (USD) | Aylık %1 | Ana Söz. §3.2.3 |
| 2+ ay ödeme gecikmesi | Noter ihtarı sonrası 7 gün içinde ödenmezse CloudServ fesih + hizmet askıya alma | Ana Söz. §3.2.3 |

---

## 6. SLA (Ek-1 §7)

### 6.1 Uptime Taahhüdü

**%99,90 aylık erişilebilirlik** (Ek-1 §7.2).

### 6.2 Kapsam

**Dahil (CloudServ sorumluluğu):**
- Fiziksel donanım (CPU, RAM, Disk, NIC, PSU)
- NBD parça değişimi
- Sunucu Yedekli (HA) mimarisi (ana + yedek kapasitenin çalışır durumda tutulması)
- Sanallaştırma platformu yönetimi (hypervisor, cluster, datastore, sanal ağ)
- Failover/failback altyapısının işletilmesi
- DRC donanım altyapısının hazır tutulması
- Yedekleme barındırma altyapısının erişilebilirliği
- Erişim hizmeti yönetimi (ISS koordinasyonu, DDoS)

**Hariç (SLA dışı):**
- Uygulama / yazılım / veritabanı / OS kaynaklı sorunlar
- Citrix Load Balancer ve FortiGate operasyonel yönetimi
- VM CRUD (oluşturma, silme, büyütme, küçültme)
- Müşteri yönetimsel hatalar / konfigürasyon değişiklikleri
- Kullanıcı erişim, kimlik/parola yönetimi
- 48+ saat önceden bildirilen planlı bakımlar

### 6.3 İhlal İndirimleri

CloudServ aylık hizmet bedeli üzerinden:

| Aylık Erişilebilirlik | İndirim |
|---|---|
| %99,90 – %99,00 | %50 |
| %99,00 – %98,00 | %100 |
| %98,00 – %96,00 | %120 |
| %96,00 altı | %150 |

- Her kesinti 1 saati aşarsa, aşan süre SLA hesabında ×2
- 3 ay üst üste hedef tutturulmazsa Müşteri tek taraflı fesih hakkı saklı (ödeme yok kalan aylar için)

---

## 7. Kaynak Tahsisi Dağıtım Kararı (2026-04-22)

### 7.1 Karar

> **⛔ KRİTİK VM SAYISI LİMİTİ: 25**
> Monitoring ve Sanallaştırma Yönetim kalemleri **VM başına** ücretlendiriliyor, 25 VM'e taahhütlü. Şu an 24 VM aktif → **1 VM slot kaldı**. Yeni VM = +₺214,33 × 2 = **+₺428,66/ay** sözleşme aşımı (Monitoring + Sanallaştırma Yönetim).

**Strateji:**
1. **VM sayısı 24'te sabit** — yeni VM açmak yerine mevcut VM'lerin atıl kaynaklarını kullan.
2. **1 VM slot rezerve** — gelecekte ek bir servis gerekirse sözleşme aşımı olmadan açılsın. Bu amaçla 1 VM'lik CPU+RAM bütçesi rezerve tutulur.
3. **KUBW worker disklerini büyüt** — Longhorn effective capacity = min(worker_data) / 3-replica. Şu an 196 GB worker → 196 GB effective. Worker'ları 1 TB yaparsak Longhorn 1 TB'lik SMP + ES + APM + Jaeger alanı sunar.
4. **Kalan CPU + RAM mevcut workhorse VM'lere dağıtılır.**

### 7.2 CPU + RAM Dağıtım Planı

**Toplam buffer:** 60 CPU + 116 GB RAM.

| Kullanım | CPU | RAM |
|---|---|---|
| **Reserve (1 slot, gelecek VM için)** | 8 | 32 GB |
| **Dağıtılacak** | 52 | 84 GB |
| **KUBW-01/02/03** (×3, +12c / +12 GB each) | +36 (3×12) | +36 (3×12) |
| **PSQL-01/02/03** (×3, +4c / +16 GB each) | +12 (3×4) | +48 (3×16) |
| **Dağıtım toplamı** | 48 | 84 |
| **Net kalan (daha esnek buffer)** | 4 | 0 |

> Yuvarlama için 4 CPU artı kaldı — KUBW'lara 1 ek CPU (+4 toplam) verilebilir veya buffer olarak bırakılır.

### 7.3 Hedef VM Kaynakları

| VM | Şu An | Hedef | Delta |
|---|---|---|---|
| ZRH-Y-KUBW-01/02/03 (×3) | 32c / 128 GB / 196G data | 44c / 140 GB / 1000G data | +12c / +12 GB / +804G |
| ZRH-Y-PSQL-01/02/03 (×3) | 16c / 96 GB / 983G data | 20c / 112 GB / 983G data | +4c / +16 GB / — |
| Rezerve (future VM) | — | 8c / 32 GB | — |

**Disk tahsisi özet:**
- KUBW worker disk bump: 3 × 804 GB = **+2.412 GB**
- PSQL disk: değişmez (983 GB yeterli, DB şu an küçük)
- Diğer VM'ler: değişmez
- Toplam disk kullanımı: ~6.800 → ~9.200 GB (kontrat 12.987 GB içinde)
- **Kalan disk buffer: ~3.800 GB** (future growth için rezerv)

**Longhorn effective capacity kazancı:**
- Önce: 196 GB (3-replica factor nedeniyle)
- Sonra: **1 TB** → ES index'leri, APM / Jaeger trace retention, SMP PVC büyüme, observability log retention için rahat alan.

**Yedekleme tahsisi:** 15.714 GB (şu an kullanılan TBD — Veeam aktif olduğunda ölçülecek).

### 7.4 Uygulama Adımları

vCenter üzerinden, **downtime'lı** resize (hot-add RAM desteği varsa RAM için downtime'sız):
1. Patroni PSQL: önce replicas (PSQL-01 → 03), sonra leader switchover + resize. CPU+RAM hot-plug olabilir, yok ise power-cycle.
2. KUBW: `kubectl drain` → VM poweroff → resize (CPU+RAM+disk extend) → poweron → Linux'ta `growpart` + `xfs_growfs` ile /mnt/data genişletme → `kubectl uncordon`. Workload rolling move edilir.
3. Longhorn: worker başına disk büyüdükten sonra Longhorn UI'dan node disk rescan (`longhorn-manager` otomatik algılar).
4. Doğrulama: `kubectl top nodes`, `df -h /mnt/data`, `patronictl list`, Longhorn UI'dan "Schedulable" capacity kontrolü.

### 7.5 Sözleşme Aşımı Yaratacak Gelecek Senaryoları (şu an uygulanmayacak)

- ⚠️ SeaweedFS 3-node (2 ek VM) → +₺428,66/ay + sözleşme amendment
- ⚠️ KUBW-04 (ek worker) → 1 slot kullanır, sonraki ekleme +₺428,66/ay sözleşme aşımı

---

## 8. Anti-Aşım Kontrol Listesi

Her yeni VM / her yeni servis önerisinde sor:

- [ ] **Monitoring slot var mı?** (25/25 sınır) — yoksa +₺214,33/ay
- [ ] **Sanallaştırma Yönetim slot var mı?** (25/25) — yoksa +₺214,33/ay
- [ ] **FortiGate FW + HA slot var mı?** (25/25 dolu) — yeni VM Forti arkasındaysa +₺187,54×2
- [ ] CPU/RAM tahsis içinde mi? — değilse overflow Intel CPU/RAM birim fiyatı
- [ ] Disk tahsis içinde mi? — aşım ucuz (₺1,50/GB) ama birikir

---

## 9. Change Log

| Tarih | Versiyon | Değişiklik |
|---|---|---|
| 2026-04-22 | v1.0 | İlk sürüm. CloudServ sözleşmesi V7.0 temelinde Zurich commercial/capacity dokümanı yaratıldı (VM-INVENTORY'den ayrıldı, erişim-kısıtlı ekipler için). Dağıtım kararı: VM sayısı 24'te sabit, 1 slot rezerv, kalan CPU+RAM KUBW + PSQL'e dağıtılır, disk aynen kalır |
