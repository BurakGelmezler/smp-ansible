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

> **✅ RESIZE HEDEFİ (2026-04-23):** §7 yeni küçültme + disk büyütme planı uygulandığında cap içi dönüyor.

| Kalem | Birim (₺) | Tahsis | Kullanılan (hedef) | Delta | Doluluk | Overflow birim |
|---|---|---|---|---|---|---|
| Intel CPU (core) | 80,37 | 304 | 276 | 28 serbest | %91 | ₺80,37/core-ay |
| Intel RAM (GB) | 36,72 | 1.012 | 948 | 64 serbest | %94 | ₺36,72/GB-ay |
| Intel Disk (GB) | 1,50 | 12.987 | ~9.260 | 3.727 serbest | %71 | ₺1,50/GB-ay |
| Yedekleme (GB) | 0,33 | 15.714 | TBD | — | — | ₺0,33/GB-ay |
| Monitoring (VM) | 214,33 | 25 | 24 | 1 | %96 | ₺214,33/VM-ay |
| Sanallaştırma Yönetim (VM) | 214,33 | 25 | 24 | 1 | %96 | ₺214,33/VM-ay |
| Forti FW | 187,54 | 25 | 25 | 0 | %100 | ₺187,54 |
| Forti FW — HA | 187,54 | 25 | 25 | 0 | %100 | ₺187,54 |
| Datacenter Erişim (Mbps) | 64,30 | 1.000 | TBD | — | — | ₺64,30/Mbps-ay |
| Citrix LB (0–100 Mbps) | 3.375,00 | 10 | TBD | — | — | ₺3.375 |
| DDoS | 32,15 | 1.000 | TBD | — | — | ₺32,15 |
| /26 IP bloğu | 2.747,39 | 1 | 1 | 0 | %100 | ₺2.747,39 |

### 2.1 RAM/CPU Dağılımı (24 aktif + 1 spare = 25 VM, 2026-04-29 live audit)

| VM grubu | Sayı | vCPU/VM | RAM/VM | vCPU Tot | RAM Tot |
|---|---|---|---|---|---|
| KUBM-01/02/03 | 3 | 8 | 24 GB | 24 | 72 |
| KUBW-01/02/03 | 3 | 32 | 112 GB | 96 | 336 |
| PSQL-01/02/03 | 3 | 16 | 64 GB | 48 | 192 |
| ETCD-01/02/03 | 3 | 2 | 4 GB | 6 | 12 |
| MONG-01/02/03 | 3 | 16 | 48 GB | 48 | 144 |
| RDIS-01/02/03 | 3 | 8 | 32 GB | 24 | 96 |
| RBMQ-01/02/03 | 3 | 8 | 24 GB | 24 | 72 |
| SWFS-01 | 1 | 2 | 8 GB | 2 | 8 |
| APGW-01/02 | 2 | 2 | 8 GB | 4 | 16 |
| **Aktif Toplam** | **24** | — | — | **276** | **948** |
| SPRK-01 (spare, provisioned) | 1 | 22 | 64 GB | 22 | 64 |
| **Toplam (live)** | **25** | — | — | **298** | **1.012** |
| Sözleşme tahsisi | — | — | — | 304 | 1.012 |
| **Boşluk** | — | — | — | **6** | **0** |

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

## 7. Kaynak Tahsisi ve Küçültme Planı (2026-04-23 revize, 2026-04-29 audit'le güncellendi)

| Kalem | Sözleşme | Mevcut (resize öncesi) | Hedef | **Live (2026-04-29)** | Headroom |
|---|---|---|---|---|---|
| CPU | 304 | 304 | 276 | **298** (aktif 276 + spare 22) | **6** serbest |
| RAM | 1.012 GB | 1.232 GB (+220 aşım) | 948 GB | **1.012 GB** (aktif 948 + spare 64) | **0** serbest |
| Disk | 12.987 GB | 6.848 GB | 9.260 GB | ~9.560 GB (aktif ~9.260 + spare 350) | ~3.427 serbest |
| VM | 25 | 24 | 24 + 1 spare | **25** (24 aktif + 1 spare) | 0 |

**Strateji:** Data layer (PSQL/Mongo/Rabbit) RAM agresif kırpılmadı (yük testinde artırılabilir); asıl kaynak Etcd + Master + Nginx over-provision'undan çıktı. SPRK-01 spare VM (22 vCPU / 64 GB / 50G OS + 300 GB data) provisioned — acil kapasite (ek worker, yeni servis prototipi) için kullanıma hazır. Longhorn capacity 196 GB → ~1 TB (worker /mnt/data).

**Spare drift not:** Plan 8 vCPU / 64 GB RAM idi (§2.1 / §10 v1.0). Bulutistan 22 vCPU / 64 GB ile teslim etti (3× CPU + aynı RAM). RAM tahsisi limitini doldurdu (1.012 GB tam dolu) — yeni RAM ihtiyacı çıkarsa renegotiation gerekir. CPU'da 6 boşluk var. Detay: `ZRH-VM-INVENTORY-v2.0.md §3.1`.

### 7.1 RAM Değişikliği Özeti

| Servis | Eski | Yeni | Not |
|---|---|---|---|
| K8s Master ×3 | 32 | 24 | Control-plane yeterli |
| K8s Worker ×3 | 128 | 112 | Simetrik, workload headroom |
| PostgreSQL ×3 | 96 | 64 | shared_buffers/effective_cache_size RAM'e göre yeniden set |
| MongoDB ×3 | 64 | 48 | WiredTiger cacheSizeGB explicit |
| RabbitMQ ×3 | 32 | 24 | vm_memory_high_watermark kontrol |
| Etcd ×3 | 16 | 4 | DB cap 2GB, overkill |
| Redis ×3 | 32 | 32 | Değişmez (in-memory kritik) |
| Nginx ×2 | 8 | 8 | Değişmez |
| SeaweedFS | 16 | 8 | Single-node, az kullanım |

### 7.2 vCPU Değişikliği Özeti

| Servis | Eski | Yeni | Not |
|---|---|---|---|
| Nginx ×2 | 4 | 2 | Reverse proxy hafif |
| Etcd ×3 | 8 | 2 | Raft single-thread I/O-bound |
| SeaweedFS | 8 | 2 | Tek node |
| Diğer tüm servisler | — | değişmez | — |

### 7.3 Disk Değişikliği Özeti

| Servis | Eski /mnt/data | Yeni | Not |
|---|---|---|---|
| K8s Worker ×3 | 196 | 1000 | Longhorn replica pool |

### 7.4 Uygulama Sırası (quorum korunarak rolling)

1. Etcd (1'er, quorum 2/3 koru)
2. K8s Master (önce kubm-02/03, leader son)
3. Patroni PSQL (replica→replica→switchover→ex-primary)
4. Mongo RS (secondary→secondary→stepDown→ex-primary)
5. RabbitMQ (1'er, cluster tolerates 1 down)
6. K8s Worker (cordon+drain → resize + disk büyütme → uncordon) — Longhorn replica rebuild bekle
7. Nginx (passive → active failover)
8. SeaweedFS (tekil, servis kısa süre kesilir)

**Worker disk genişletme:**
```
growpart /dev/sdb 1 && xfs_growfs /mnt/data && kubectl uncordon zrh-y-kubw-XX
```

### 7.5 Dokunulmayacak

```
RDIS × 3      32 GB RAM / 8 vCPU / 97 GB disk   (in-memory cache kritik)
APGW × 2      8 GB RAM                          (RAM değişmez, CPU 4→2)
```

### Gelecekte sözleşme aşımı (şu an yok)

- SeaweedFS 3-node (2 ek VM) → +₺428,66/ay
- KUBW-04 ek worker → 1 slot kullanır, sonraki ekleme +₺428,66/ay
- PSQL RAM bump → CloudServ RAM limit renegotiation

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
| 2026-04-22 | v1.1 | Gerçek RAM tahsisi hesaplandı: 1.232 GB (sözleşme 1.012 GB — **+220 GB aşım**, ~₺8.078/ay overage riski). §7 tamamen yeniden yazıldı — "kaynak ekleme" planı yerine **küçültme planı**: 9 VM'de RAM kısma (RDIS/MONG 32→16, 64→32; KUBW 128→96) + 3 KUBW VM'de disk artışı (196→1000 GB) aynı poweroff'ta. Sonuç: RAM 992 GB, Longhorn capacity ~1 TB |
| 2026-04-29 | v1.2 | **Live spec audit (25 VM × dmidecode + nproc).** Spare VM `zrh-y-sprk-01` (192.168.74.42, root: `<REDACTED — rotate>`) Bulutistan tarafından provisioned — plan 8 vCPU / 64 GB idi, gerçek **22 vCPU / 64 GB** + 50G OS + 300 GB data (3× CPU, aynı RAM). §2.1 tablosu live'a göre yeniden yazıldı: aktif 276 vCPU / 948 GB + spare 22/64 = **toplam 298/1.012**, sözleşme tahsisi 304/1.012, **boşluk 6 vCPU + 0 GB** (RAM tam dolu). §7 master tablosuna "Live (2026-04-29)" sütunu eklendi. SPRK-01 detayları VM-INVENTORY §3.1'de. **Aksiyon:** RAM ihtiyacı çıkarsa renegotiation gerekir (1.012 GB tahsis tam dolu). SWFS-01 spec drift de düzeltildi (doc'taki 8/16 hiç realize olmamıştı, live 2/8 — VM-INVENTORY §2.5'te detay) |
