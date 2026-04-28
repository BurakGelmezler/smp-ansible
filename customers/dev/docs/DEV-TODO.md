# DEV Ortami — Kalan Tasklar

**Tarih:** 2026-04-18 | **Guncelleme:** Oracle + Kafka + IBMQ tamam, ATST Rocky 9.7 rebuild bekliyor.

---

## 🟡 Orta Oncelik

### 1. K8s Ghost Node: smstg-kubm01
**Durum:** Master OS hostname degistirdikten sonra K8s'te eski etcd member entry kaldi. Aktif kontrol duzlemi pod'lari (etcd, kube-apiserver, controller-manager, scheduler, cilium) `smstg-kubm01` nodeName'inde pinned. `kubectl delete node` etcd split-brain riski. Cozum: master full RKE2 reinstall (~30dk maintenance window).

### 2. ATST VM rebuild (Rocky 9.7)
**Durum:** 4 VM (DEV-X-ATST-01..04, 10.111.46.140-143) su anda CentOS 9 ve SSH cred kayip. Hedef: Rocky 9.7'ye OS upgrade + ayni IP + ayni isim + ayni cred + thor sudoers + passwordless SSH key.

**Onerilen:** Gece batch — destroy + recreate via vCenter + cloud-init kickstart.

---

## 🟢 Dusuk Oncelik

### 3. Vault PKI role'leri UAT/PROD icin
**Durum:** DEV'de PKI roles `*.smartmessage.com` wildcard'lari icerir. UAT/PROD Vault instance'larinda ayni guncelleme gerekli.

### 4. MSSQL OS hostname mismatch
**Durum:** OS hostname `dev-x-msql-01` ama MSSQL internal SERVERNAME hala `SMSTG-SQL01`. `sp_dropserver` + `sp_addserver` ile guncelle (cosmetic, calisma ya etkisi yok).

---

## ✅ Tamamlanan (2026-04-17 / 2026-04-18 sessionlari)

### Data Layer SSL/TLS
| Servis | Port | TLS | Cert | Cred |
|--------|------|-----|------|------|
| PostgreSQL | 5432 | ✅ | SmartMessage CA | `smartmessage_dev_usr` / `lS8!i1Xd1Bu895` |
| MongoDB | 27017 | ✅ | SmartMessage CA | `odc` / `46xE+aJ(7Cl<` |
| Redis | 6379 + 6380 (TLS) | ✅ | SmartMessage CA | - / `TLZWInNxgCfhkym63d6OiJHI` |
| RabbitMQ | 5672 + 5671 (TLS) | ✅ | SmartMessage CA | `smartmessage` / `bk2ygVcQRPg69DDH` |
| **Oracle** | **1521 + 1522 (TCPS)** | **✅** | `oracle.sandbox.smp` | `system` / `DevOracle2027_safe` |
| **Kafka** | **9092 + 9093 (SSL)** | **✅** | `kafka.sandbox.smp` | - |
| **IBM MQ** | **1414 + 9443** | **✅** | `ibmmq.sandbox.smp` | `mqadmin` / `mqadmin` |
| MSSQL | 1433 (TDS-TLS) | ✅ | `encrypt_option=TRUE` | `sa` / `TestMssql2026!Str0ng` |

### Ansible Role Fix'leri (MERGED)
- **MR !4** (`fix/OK_dev-ibmmq-ansible-bugs`) — IBM MQ + Oracle clean install
- **MR !5** (`fix/OK_dev-kafka-tls-resource-tuning`) — Kafka TLS + DEV resource rebalance
- **MR !6** (`fix/OK_dev-oracle-kafka-ui-fixes`) — Oracle sqlnet.ora BEQ + handler env + configure sentinel + Kafka UI Quadlet

### Infra
- Tum DEV VM'leri vCenter'da `DEV-X-*` rename + folder move (19 + 4 ATST = 23 VM)
- 19/19 DEV VM'in OS hostname'i `dev-x-*`
- `thor` NOPASSWD:ALL + ortak ed25519 key tum 19 VM'e dagitildi
- `root` SSH login disabled (drop-in `/etc/ssh/sshd_config.d/`)
- DEV resource rebalance: RBMQ 8c/16G (up), KFKA 4c/8G (down), IBMQ 2c/4G (down)
- `.106` clone Oracle artifact + `.107` stale mqm/oracle cleanup
