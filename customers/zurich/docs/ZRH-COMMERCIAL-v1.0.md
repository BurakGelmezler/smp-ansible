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

> **⚠️ RAM LİMİT AŞIMI:** 24 VM'in fiili RAM toplamı **1.232 GB** — sözleşme tahsisi **1.012 GB**. **220 GB aşım** → hybrid billing ile **+₺8.078/ay** overage riski. [§7 Kaynak Tahsisi ve Küçültme Planı](#7-kaynak-tahsisi-ve-küçültme-planı) uygulanmalı.

| Kalem | Birim (₺) | Tahsis | Kullanılan (fiili) | Delta | Doluluk | Overflow birim |
|---|---|---|---|---|---|---|
| Intel CPU (core) | 80,37 | 304 | 304 | 0 | %100 | ₺80,37/core-ay |
| Intel RAM (GB) | 36,72 | 1.012 | **1.232** | **+220 aşım** | **%122** | ₺36,72/GB-ay |
| Intel Disk (GB) | 1,50 | 12.987 | ~6.848 | 6.139 | %53 | ₺1,50/GB-ay |
| Yedekleme (GB) | 0,33 | 15.714 | TBD | — | — | ₺0,33/GB-ay |
| Monitoring (VM) | 214,33 | 25 | 24 | 1 | %96 | ₺214,33/VM-ay |
| Sanallaştırma Yönetim (VM) | 214,33 | 25 | 24 | 1 | %96 | ₺214,33/VM-ay |
| Forti FW | 187,54 | 25 | 25 | 0 | %100 | ₺187,54 |
| Forti FW — HA | 187,54 | 25 | 25 | 0 | %100 | ₺187,54 |
| Datacenter Erişim (Mbps) | 64,30 | 1.000 | TBD | — | — | ₺64,30/Mbps-ay |
| Citrix LB (0–100 Mbps) | 3.375,00 | 10 | TBD | — | — | ₺3.375 |
| DDoS | 32,15 | 1.000 | TBD | — | — | ₺32,15 |
| /26 IP bloğu | 2.747,39 | 1 | 1 | 0 | %100 | ₺2.747,39 |

### 2.1 Fiili RAM Dağılımı (24 VM)

| VM grubu | Sayı | RAM/VM | Toplam |
|---|---|---|---|
| KUBM-01/02/03 | 3 | 32 GB | 96 |
| KUBW-01/02/03 | 3 | 128 GB | 384 |
| PSQL-01/02/03 | 3 | 96 GB | 288 |
| ETCD-01/02/03 | 3 | 16 GB | 48 |
| MONG-01/02/03 | 3 | 64 GB | 192 |
| RDIS-01/02/03 | 3 | 32 GB | 96 |
| RBMQ-01/02/03 | 3 | 32 GB | 96 |
| SWFS-01 | 1 | 16 GB | 16 |
| APGW-01/02 | 2 | 8 GB | 16 |
| **Toplam** | **24** | — | **1.232 GB** |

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

## 7. Kaynak Tahsisi ve Küçültme Planı (2026-04-22)

| Kalem | Sözleşme | Fiili | Delta |
|---|---|---|---|
| CPU | 304 | 304 | 0 |
| RAM | 1.012 GB | 1.232 GB | +220 GB aşım |
| Disk | 12.987 GB | 6.848 GB | 6.139 GB serbest |
| VM | 25 | 24 | 1 slot |

Hedef: RAM 1.232 → 992 GB (−240 GB); Longhorn capacity 196 GB → 1 TB. Sıra: replica/passive → leader.

```
1) ZRH-Y-RDIS-02 (192.168.74.27) — slave
    RAM: 32 → 16 GB

2) ZRH-Y-RDIS-03 (192.168.74.28) — slave
    RAM: 32 → 16 GB

3) ZRH-Y-MONG-02 (192.168.74.24) — RS secondary
    RAM: 64 → 32 GB

4) ZRH-Y-MONG-03 (192.168.74.25) — RS secondary
    RAM: 64 → 32 GB

5) ZRH-Y-KUBW-01 (192.168.74.17) — K8s worker
    RAM: 128 → 96 GB
    Data disk: 196 → 1000 GB
    Öncesi: kubectl drain zrh-y-kubw-01 --ignore-daemonsets --delete-emptydir-data
    Sonrası: growpart /dev/sdb 1 && xfs_growfs /mnt/data && kubectl uncordon zrh-y-kubw-01

6) ZRH-Y-KUBW-02 (192.168.74.18) — K8s worker
    RAM: 128 → 96 GB
    Data disk: 196 → 1000 GB

7) ZRH-Y-KUBW-03 (192.168.74.19) — K8s worker
    RAM: 128 → 96 GB
    Data disk: 196 → 1000 GB

8) ZRH-Y-MONG-01 (192.168.74.23) — RS primary
    RAM: 64 → 32 GB
    Öncesi: rs.stepDown(60)

9) ZRH-Y-RDIS-01 (192.168.74.26) — Redis master
    RAM: 32 → 16 GB
    Öncesi: redis-cli -p 26379 sentinel failover smp-redis
```

Özet:
- RAM kesim: −240 GB → 992 GB (sözleşme 1.012 GB içinde, 20 GB buffer)
- Disk artış: +2.412 GB → 9.260 GB (sözleşme 12.987 GB içinde, 3.727 GB buffer)
- Longhorn effective capacity: 196 GB → ~1 TB

### Dokunulmayacak

```
KUBM × 3      32 GB RAM / 81-97 GB disk
PSQL × 3      96 GB RAM / 983 GB disk
ETCD × 3      16 GB RAM / 97 GB disk
RBMQ × 3      32 GB RAM / 196 GB disk
SWFS × 1      16 GB RAM / 196 GB disk
APGW × 2      8 GB RAM / 97 GB disk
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
