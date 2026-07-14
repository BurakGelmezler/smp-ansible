# SmartMessage PROD MTA — VM Inventory & OS-level Access

**Version:** 1.0 | **Tarih:** 2026-05-11 | **Ortam:** PROD MTA | **DC:** Doruk Net (X), ESXi 82

> **Hand-maintained** — `customer-docs` role tarafından YAZILMAZ (override `customers/prod-mta/group_vars/all/main.yml`).
> **Uygulama/servis credential'ları** için `PROD-MTA-ACCESS.md` dosyasına bakınız.
> **Disaster recovery prosedürleri** için `disaster-recovery/` dizinine bakınız.
> Bu dosya sadece **VM envanteri + OS-level erişim** içindir.
>
> ⚠️ Bu cluster **Bulutistan PROD** (`customers/prod/`, 10.51.165.x, `prd-y-*`) ile KARIŞTIRILMAMALI — ayrı DC, ayrı network, sadece MTA workload taşır.

---

## Scope

Bu repo + bu kurulum **yalnızca** aşağıdaki 6 VM'i yönetir:

| Grup | Sayı | IP'ler | Hostnames |
|------|------|--------|-----------|
| K8s Master | 1 | 10.111.73.70 | prd-x-kubm-01 |
| K8s Worker | 5 | 10.111.73.71-75 | prd-x-kubw-01..05 |
| **TOPLAM** | **6** | | |

Bu listede olmayan VM'e dokunulmaz. Cluster zaten kuruldu — bu inventory mevcut state'i declarative olarak tanımlar.

---

## Adlandırma Standardı

- **VM Name (vCenter):** `PRD-X-{ROL}-{NUMARA}` (UPPERCASE)
- **OS Hostname:** `prd-x-{rol}-{numara}` (lowercase)
- **Suffix `-X`:** Doruk Net DC (`-Y` = Bulutistan)
- **`<ROL>`** = 4 karakter (KUBM, KUBW)

---

## Network

| Zone | CIDR | Açıklama |
|------|------|----------|
| Cluster (ens192) | `10.111.73.0/24` | K8s API, pod-pod, Cilium. Gateway 10.111.73.1 |
| Public (ens224) | `212.2.200.192/27` | Outbound gateway routing (worker'larda). Gateway 212.2.200.193 |
| Public extra | `212.2.203.0/24` | dummy0 outbound source IP pool (~145-222 aralığı aktif) |
| K8s Pod | `10.42.0.0/16` | Cilium (eBPF, kubeProxy replaced) |
| K8s Service | `10.43.0.0/16` | ClusterIP range |
| K8s API | `10.111.73.70:6443` | Tek master, kube-vip YOK (HA için 3 master + kube-vip planı open) |
| VLAN cluster | 73 | ens192 |
| VLAN public | 376 | ens224 (Doruk DC public segment) |

**DNS:** `10.111.74.10` (Doruk internal) + `8.8.8.8` (fallback)
**DNS search:** `smartmessage.com`

> Per-worker IP partition (dummy0): `disaster-recovery/01-vm-network.md` "Per-worker IP partition" tablosu.

---

## 0. Ansible-Vault Password

```
Password file:  ~/.config/ansible/prod-mta-vault-pass   (operator Mac, chmod 600)
```

⚠️ Bulutistan PROD'un vault password'unden **AYRI dosya** — yanlış inventory'ye komut girip kazara değişiklik yapma riskini önler.

Encrypted dosyaları görüntüle:
```bash
ansible-vault view customers/prod-mta/group_vars/all/vault.yml \
  --vault-password-file=~/.config/ansible/prod-mta-vault-pass

ansible-vault view customers/prod-mta/host_vars/prd-x-kubm-01.yml \
  --vault-password-file=~/.config/ansible/prod-mta-vault-pass
```

## 0.1. thor SSH Key

```
Private:     ~/.ssh/prod-mta-thor          (cluster-specific, ed25519, mode 600)
Public:      ~/.ssh/prod-mta-thor.pub
Pubkey:      ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBD9IWQ0DOT0CS/2GJPcO5Xrc+h2qeijtwhF5CS+BJF3 thor@prod-mta-cluster-2026-05-12
Fingerprint: SHA256:mRC8jrasoqmGBVqFiC9k4VbOlO/EBzP+YyEV250X5I8
Vault path:  smp/infrastructure/ssh_keys/prod_thor (PROD-MTA Vault — private_key + public_key fields)
```

> Bulutistan PROD'un `~/.ssh/prod-thor` key'inden **AYRI**. PROD-MTA 2026-05-12 bootstrap'inde kendi ed25519 key'iyle gelmiş; cluster'ın `/home/thor/.ssh/authorized_keys`'inde sadece bu pubkey var. Yeni operator: Vault'tan `private_key` + `public_key` field'larını `~/.ssh/prod-mta-thor{,.pub}` dosyalarına indirir, `chmod 600` (private) / `644` (public).

`vm-bootstrap` bu public key'i her VM'in `/home/thor/.ssh/authorized_keys`'ine push eder. Şu an cluster'da thor user mevcut, key push edilmiş, root SSH password ile hala erişilebiliyor (cluster ilk kurulumdan beri böyle).

---

## 1. K8s Cluster Node'ları (1 master + 5 worker)

Cluster 2026-04-07'de Doruk DC ESXi 82'de yeniden kuruldu. 3-master HA + 5 worker tamamı Ready (2026-05-12 kubm-03 join, kube-vip 10.111.73.10 ARP VIP aktif), RKE2 v1.35.4+rke2r1 + kernel 5.14.0-611.54.1 (2026-05-12 rolling upgrade).

| VM (vCenter) | OS Hostname | IP (ens192) | IP (ens224) | vCPU | RAM | OS Disk | Data Disk | Role | SSH root | SSH thor |
|--------------|-------------|-------------|-------------|------|-----|---------|-----------|------|----------|----------|
| PRD-X-KUBM-01 | prd-x-kubm-01 | 10.111.73.70 | — | 4 | 16 GB | 50G | — | master, etcd, control-plane | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-X-KUBW-01 | prd-x-kubw-01 | 10.111.73.71 | 212.2.200.194 | 8 | 32 GB | 50G | 200G | worker (smpmta DS, smp-observability PV'leri) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-X-KUBW-02 | prd-x-kubw-02 | 10.111.73.72 | 212.2.200.195 | 8 | 32 GB | 50G | 200G | worker (**Dragonfly PV pin'li**) | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-X-KUBW-03 | prd-x-kubw-03 | 10.111.73.73 | 212.2.200.196 | 8 | 32 GB | 50G | 200G | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-X-KUBW-04 | prd-x-kubw-04 | 10.111.73.74 | 212.2.200.197 | 8 | 32 GB | 50G | 200G | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |
| PRD-X-KUBW-05 | prd-x-kubw-05 | 10.111.73.75 | 212.2.200.198 | 8 | 32 GB | 50G | 200G | worker | `<REDACTED — rotate>` | `<REDACTED — rotate>` |

> ⚠️ Tablodaki şifreler `host_vars/<host>.yml`'da plaintext yazılı — **commit öncesi ansible-vault encrypt edilmeli**.
> ⚠️ Cluster zaten çalışıyor → şifre değişikliği yapılmaz, sadece referans için tabloda.

**API endpoint:** `https://10.111.73.70:6443`
**Kubeconfig (operator):** `~/.kube/prod-mta-config`
**Control-plane VIP:** YOK (tek master, kube-vip kurulmadı — open task)

---

## 2. Critical Local PV pinning (worker'lar arası)

PROD MTA cluster Longhorn KULLANMAZ. Bunun yerine local PV'ler (hostPath) ile çalışır.
Her PV bir worker'a pin'lidir (`nodeAffinity` ile). O worker düşerse PV bind olmaz.

| Worker | Pin'li PV(ler) | Konum | Boyut | Tüketici |
|--------|----------------|-------|-------|----------|
| prd-x-kubw-01 | `es-data-pv` | `/data/elasticsearch` | 50Gi | smp-observability ECK Elasticsearch |
| prd-x-kubw-01 | `grafana-data-pv` | `/data/grafana` | 5Gi | smp-observability Grafana |
| prd-x-kubw-01 | `prometheus-data-pv` | `/data/prometheus` | 20Gi | smp-observability Prometheus |
| prd-x-kubw-02 | `dragonfly-data-pv` | `/data/dragonfly-persistent` | 20Gi | smp-mta Dragonfly (MTA state!) |
| (her worker) | `smpmta-spool-pv` (DaemonSet hostPath) | `/var/spool/kumomta` | 20Gi | smp-mta SMPMTA spool (her worker'da ayrı) |

⚠️ **kubw-01 SPOF** — ES + Grafana + Prometheus aynı worker'da. Worker fail olursa observability tamamen gider.
⚠️ **kubw-02 SPOF** — Dragonfly state tek pod tek PV'de. Worker fail olursa MTA routing/source/pool/DKIM config kaybolur (Dragonfly snapshot şart).

---

## 3. Network Interface Detayı (per worker)

Her worker'da iki fiziksel NIC + bir dummy interface:

| NIC | Amaç | Subnet | Kullanım |
|-----|------|--------|----------|
| `ens192` | Cluster | `10.111.73.0/24` | K8s API, pod-pod, Cilium dataplane |
| `ens224` | Public GW | `212.2.200.192/27` | SMTP outbound — sadece gateway routing için |
| `dummy0` | MTA source IPs | `212.2.{200,203}.x/32` (per worker partition) | Outbound source binding (kumomta bind) |

**Default route:** `ens192` üzerinden (cluster).
**Policy route table 100:** `ens224` → 212.2.200.193 gateway. dummy0 IP'leri buraya yönlendiriliyor.

dummy0 IP partition tablosu (özet):

| Worker | 212.2.200.x dummy0 | 212.2.203.x dummy0 | Toplam |
|--------|---------------------|---------------------|--------|
| kubw-01 | 162-171 (10) | 146-158, 162-163 (15) | 25 |
| kubw-02 | 172-181 (10) | 164-177 (14) | 24 |
| kubw-03 | 182-190, 200 (10) | 178-190, 194 (14) | 24 |
| kubw-04 | 201-210 (10) | 195-208 (14) | 24 |
| kubw-05 | 211-220 (10) | 209-222 (14) | 24 |
| **TOPLAM** | **50** | **71** | **121** |

> Detaylı tablo + `mta-ips.sh` doğru içerik: `disaster-recovery/01-vm-network.md`.
> ⚠️ Şu an `mta-ips.sh` 5 worker'da da BOZUK (`$i` yerine `\`). Reboot riski var, fix planı: `disaster-recovery/01-vm-network.md` "Bilinen problemler".

---

## 4. ESXi / vCenter (Doruk DC)

| Bilgi | Değer |
|-------|-------|
| ESXi Host | ESXi 82 (`10.111.109.82`) |
| Web UI | `https://10.111.109.82/ui` |
| Credentials | `root` / `<REDACTED — rotate>` (CLAUDE.md "VMware ESXi Hosts") |
| CPU | 32x AMD EPYC 7502P |
| Memory | 767.87 GB |
| Storage | 18.09 TB |
| Hardware | Supermicro AS-2113S-WTRT |
| vCenter | `https://10.111.109.150/sdk` |
| vCenter user | `administrator@vsphere.local` / `Px6kTv8Yz1JsA/SM` |
| Datacenter | `Doruk` |

VM oluşturma standartları için root **CLAUDE.md** "VM Oluşturma Standartları" bölümüne bak (timezone Europe/Istanbul, vmxnet3, pvscsi, thin provisioned).

---

## 5. OS-level Detay (2026-05-11 audit)

Tüm 6 VM ortak:
- **OS:** Rocky Linux 9.7 (Blue Onyx)
- **Kernel:** `5.14.0-611.36.1.el9_7.x86_64`
- **SELinux:** Permissive
- **Firewalld:** **disabled + masked** (CLAUDE.md K8s node standardı)
- **NTP synced:** Yes (chronyd)
- **Swap:** Aktif değil (K8s prereq, kapatılmış)
- **SSH harden:** thor user + ed25519 key push edilmiş, root SSH password ile hala mevcut (kapatılmadı)
- **DNS:** 10.111.74.10 + 8.8.8.8 (`/etc/resolv.conf`)
- **NetworkManager:** Aktif, `/etc/NetworkManager/conf.d/99-no-dns.conf` ile DNS overwrite kapalı

Worker-only (kubw-01..05):
- **`/data` 200G ext4** mounted ✓
- **`/etc/sysctl.d/99-disable-ipv6.conf`** (IPv6 disable — MTA için kritik, 2026-05)
- **`/etc/systemd/system/mta-ips.service`** (dummy0 + policy route table 100 setup)
- **`/usr/local/bin/mta-ips.sh`** (⚠️ bozuk — `$i` → `\`, fix bekliyor)

Master-only (kubm-01):
- **`/etc/rancher/rke2/config.yaml`** — tls-san, cni: cilium, disable-kube-proxy: true
- **`/var/lib/rancher/rke2/server/manifests/rke2-cilium-config.yaml`** — Cilium HelmChartConfig override
- **etcd snapshot:** Default policy (günde 1, son 5 saklanır) — `<REDACTED — rotate>`

---

## 6. Systemd Unit'ler (kritik)

Worker:

| Unit | Amaç | Etkin? |
|------|------|--------|
| `rke2-agent.service` | K8s worker (kubelet + containerd) | ⛔ enable, asla disable etme |
| `mta-ips.service` | dummy0 IP setup (boot-time) | ⛔ enable, ⚠️ script BOZUK (open task) |
| `chronyd.service` | NTP | ✅ enable |
| `firewalld.service` | (DISABLED + MASKED) | ✅ kapalı, açma |

Master:

| Unit | Amaç | Etkin? |
|------|------|--------|
| `rke2-server.service` | K8s control plane + etcd | ⛔ enable, asla disable etme |
| `chronyd.service` | NTP | ✅ enable |
| `firewalld.service` | (DISABLED + MASKED) | ✅ kapalı |

---

## 7. Disk Layout

| VM | Disk 1 (OS) | Disk 2 (Data) | Mount | Kullanım |
|----|-------------|---------------|-------|----------|
| Master | 50 GB LVM ext4 | — | — | etcd + containerd + rke2 server |
| Worker | 50 GB LVM ext4 | 200 GB LVM ext4 | `/data` | local PV'ler + smpmta spool |

Worker `/data` altında alt-dizinler:
```
/data/
├── dragonfly-persistent/      (sadece kubw-02 — Dragonfly RDB snapshot'ları)
├── elasticsearch/             (sadece kubw-01 — ES index data)
├── grafana/                   (sadece kubw-01 — dashboard storage)
├── prometheus/                (sadece kubw-01 — TSDB data)
```

Worker hostPath (DaemonSet — her worker'da):
```
/var/spool/kumomta/
├── data/                       (smpmta spool — bekleyen mail data)
├── meta/                       (smpmta spool — bekleyen mail meta)
└── tsa.db                      (TSA sqlite)
/var/log/kumomta/               (kumomta access/error logs)
```

---

## 8. Ansible Komutları

### Connectivity test
```bash
ansible -i customers/prod-mta/k8s.yml all -m ping \
  --vault-password-file=~/.config/ansible/prod-mta-vault-pass
```

### Ad-hoc komut
```bash
ansible -i customers/prod-mta/k8s.yml all -m shell -a 'uptime' \
  --vault-password-file=~/.config/ansible/prod-mta-vault-pass
```

### Customer docs render (DELIVERY-REPORT + open-bookmarks)
```bash
ansible-playbook -i customers/prod-mta/k8s.yml playbooks/docs.yml \
  --vault-password-file=~/.config/ansible/prod-mta-vault-pass
```

### ⛔ ASLA ÇALIŞTIRILMAYACAK
```bash
# Bunlar cluster'ı yeniden kurar / network'ü ezer / common role çalıştırır:
ansible-playbook -i customers/prod-mta/k8s.yml playbooks/kubernetes.yml   # ❌ RKE2 wipe + reinstall
ansible-playbook -i customers/prod-mta/k8s.yml playbooks/site.yml         # ❌ data layer + common
ansible-playbook -i customers/prod-mta/k8s.yml playbooks/common.yml       # ❌ /etc/resolv.conf + sysctl + firewall
ansible-playbook -i customers/prod-mta/k8s.yml playbooks/certificates.yml # ❌ /etc/pki override
```

---

## 9. Backup (state snapshot)

| Konu | Dosya |
|------|-------|
| K8s state (HCC, smp-mta dump, ECK, helm manifests) | `backups/2026-05-11/k8s/` |
| VM master config (RKE2 server, manifests, sysctl) | `backups/2026-05-11/vm-master/prd-x-kubm-01/` |
| VM worker config (mta-ips, sysctl, network state) | `backups/2026-05-11/vm-workers/prd-x-kubw-{01..05}/` |
| Restore senaryoları | `backups/2026-05-11/README.md` |

---

## 10. Change Log

| Tarih | Değişiklik | Yapan |
|-------|-----------|-------|
| 2026-05-11 | v1.0 — İlk VM inventory dosyası (cluster zaten kurulu, declarative kayıt). DR docs + state backup eklendi. | OK |
| 2026-05-10 | Cilium HelmChartConfig fix (k8sServiceHost 10.111.68.90 → 10.111.73.70 + dashboards.namespace observability → smp-observability). | OK |
| 2026-04-07 | Cluster rebuild — 5 worker provisioned (kubw-04, kubw-05 yeni). Aynı IP'ler. | OK |
| 2026-04-?? | İlk PROD MTA cluster kurulum (Doruk DC, ESXi 82). | OK |
