# SmartMessage Platform — Delivery Report

**Customer:** PROD MTA
**Deployment:** PROD MTA
**Rendered:** 2026-05-11T14:00:00Z
**Prepared by:** SmartMessage DevOps Team

> Bu rapor `customer-docs` role tarafından üretilen şablonun PROD MTA için
> el-yapım versiyonudur (Bulutistan PROD'dan adapte). Bir sonraki
> `ansible-playbook -i customers/prod-mta/k8s.yml playbooks/docs.yml`
> çalıştırmasında otomatik render yapılır ve bu dosya üzerine yazılır.

---

## 1. Executive Summary

Bu cluster **MTA-only workload** taşıyan ayrık bir K8s cluster'dır. SmartMessage
platformunun **mail dispatch katmanını** (SMPMTA + TSA + Dragonfly +
management console) host eder. Bulutistan PROD ile **bütünleşik DEĞİL** —
ayrı DC (Doruk), ayrı network segment, ayrı kubeconfig.

| Category | Status |
|----------|--------|
| Kubernetes cluster (RKE2 v1.35.4) | ✅ 8 nodes (3 control-plane HA + 5 worker) |
| Cluster networking | ✅ Cilium v1.19.1 (eBPF, KPR enabled) + Hubble |
| Cluster storage | ⚠️ Longhorn YOK — local PV'ler (Dragonfly→kubw-02, ECK/Prom/Grafana→kubw-01) |
| Data layer (HA) | N/A — bu cluster'da managed PG/Mongo/RMQ yok (Dragonfly inline) |
| Object storage | N/A — bu cluster'da SeaweedFS yok |
| TLS PKI | ⏳ Vault yok (cert_provider: static) — open task |
| Observability | ✅ Elastic stack (ECK) + Prometheus/Grafana + Jaeger + OTel |
| Cluster management UI | ❌ Rancher yok |
| GitOps (continuous delivery) | ⏳ ArgoCD yok (helm direct deploy, planlı) |
| SMP platform services | ✅ smp-mta DaemonSet + TSA + Dragonfly + mgmt console |
| Public DNS & PTR | ⚠️ A records OK, PTR pending (network team) |

---

## 2. Network Topology

```
                 Internet
                    |
            [Doruk DC Edge / VLAN 376]
                    |
                    v
  +-----------------------------------------+
  |    KUBERNETES CLUSTER (RKE2)            |
  |    API: 10.111.73.70:6443 (single)      |
  |                                         |
  |    1 x control-plane node (etcd, kubm) |
  |    5 x worker nodes (DaemonSet smpmta)  |
  |    CNI: Cilium + Hubble (KPR enabled)   |
  |    Storage: local PV'ler (no Longhorn)  |
  +-----------------------------------------+
                    |
        ens224 (per worker, public NIC)
                    |
                    v
  +-----------------------------------------+
  |    PUBLIC EGRESS (SMTP outbound)        |
  |    VLAN 376 — 212.2.200.192/27 +        |
  |                212.2.203.0/24           |
  |    Gateway: 212.2.200.193               |
  |    dummy0 source IPs: 42 + ~80 rezerv   |
  |    Policy route table 100               |
  +-----------------------------------------+
```

### Subnet Allocation

| Zone | CIDR | Açıklama |
|------|------|----------|
| Cluster (ens192) | `10.111.73.0/24` | K8s control-plane + pod-pod |
| Public (ens224) | `212.2.200.192/27` | Outbound gateway routing |
| Public extra | `212.2.203.0/24` | Outbound source IP pool (kısmen, 146-222 aralığı) |
| K8s Pod | `10.42.0.0/16` | Cilium pod CIDR |
| K8s Service | `10.43.0.0/16` | ClusterIP range |

---

## 3. Resource Summary

| Metric | Value |
|--------|-------|
| Total virtual machines | 6 |
| Kubernetes nodes | 6 (1 master + 5 worker) |
| Data-layer VMs (external) | 0 — cluster içi Dragonfly, dış managed data layer yok |
| Total vCPU | 44 (4 master + 40 worker) |
| Total RAM | 176 GB (16 master + 160 worker) |
| Total disk (OS+data) | 1.3 TB |
| Public outbound IPs | 42 active source pool / 121 dummy0 toplam / 79 rezerv |
| Operating system | Rocky Linux 9.7 |
| K8s distribution | RKE2 v1.35.4+rke2r1 |
| CNI | Cilium v1.19.1 (eBPF, KPR enabled) |
| Storage | Local PV (no Longhorn) — 4 PV worker'a pin'li |

---

## 4. Platform Services Deployed

| Namespace | İçerik | Açıklama |
|-----------|--------|----------|
| `smp-mta` | smpmta DaemonSet + TSA + Dragonfly + management console | Ana MTA workload |
| `smp-observability` | ECK Elasticsearch + Kibana + Prometheus + Grafana + Alertmanager + Jaeger + OTel Collector | Tam observability stack |
| `kube-system` | RKE2 + Cilium + Hubble (relay + UI) + CoreDNS + Ingress-Nginx + Metrics Server | K8s core |
| `default` | (boş — temizlendi 2026-05-11) | Eski debug pod'lar silindi |
| `cert-manager` | (kurulu değil) | TLS PKI plan |
| `cattle-system` | (Rancher kurulu değil) | Open task |
| `argocd` | (kurulu değil) | Open task |
| `vault` | (kurulu değil) | Open task |
| `longhorn-system` | (KURULMAYACAK) | Local PV stratejisi |

**Helm releases:**
- `smp-mta` — smp-helm/smp-mta chart (v25+)
- `elastic-operator` — eck-operator 3.3.2
- `kube-prometheus` — kube-prometheus-stack 82.17.0
- `jaeger` — jaeger 4.6.0
- `otel-collector` — opentelemetry-collector 0.147.1

---

## 5. Security Posture

- **Cluster auth** — RKE2 default (K8s service accounts + token auth). Bearer token rotation manual.
- **SSH access** — Per-VM unique root passwords (ansible-vault encrypted); day-to-day administration `thor` non-root user with SSH-key auth + NOPASSWD sudo.
- **TLS PKI** — Şu an `cert_provider: static` (Vault PKI kurulmadı). Internal service-to-service trafiği plain HTTP. Open task: Vault PKI integration.
- **Firewall** — RKE2 standard: firewalld disabled + masked (Cilium + iptables NetworkPolicy üstlenmiş durumda).
- **Vault** — Cluster içinde Vault yok. Bulutistan Vault'a network erişimi de yok (Doruk DC). Secret'lar K8s native Secret olarak.
- **Network isolation** — Cilium NetworkPolicy (smp-mta için tanımlı değil — `networkPolicy.enabled: false`).
- **Image pull** — `github-imagepull` secret (smp-mta ns), GitHub PAT ile (chart hedef; ghcr.io/smartmessage/*). Live cluster şu an `gitlab-registry` ile eski gitlab image'da — helm upgrade ile geçecek (2025 GitLab → GitHub migrasyonu).
- **DKIM private keys** — `smpmta-dkim-keys` K8s Secret. ⚠️ Off-cluster backup eksik.
- **Audit log** — kube-audit standard config. Centralized log yok (Filebeat/Fluent Bit henüz kurulmadı).

---

## 6. Kubernetes Cluster

| Bilgi | Değer |
|-------|-------|
| Distribution | RKE2 v1.35.4+rke2r1 |
| Master | prd-x-kubm-01 (10.111.73.70) |
| Workers | prd-x-kubw-01..05 (10.111.73.71-75) |
| CNI | Cilium v1.19.1 (eBPF + kubeProxyReplacement) |
| Service Discovery | CoreDNS |
| Ingress | rke2-ingress-nginx |
| HelmChartConfig override | `kube-system/rke2-cilium` (k8sServiceHost: 10.111.73.70 + dashboards.namespace: smp-observability) |
| Hubble UI | NodePort 31235 |

⚠️ Single master = SPOF. 3-master HA planı open task (kube-vip ile).

---

## 7. SMP MTA Workload

| Bileşen | Tür | Replica | Konum |
|---------|-----|---------|-------|
| smpmta | DaemonSet (kumomta) | 5 (her worker'da 1) | hostNetwork, smp-mta ns |
| smpmta-tsa | StatefulSet (Traffic Shaping) | 2 | smp-mta ns |
| dragonfly | Deployment | 1 | smp-mta ns, **prd-x-kubw-02 pinned** (local PV) |
| smp-mta-management | Deployment | 1 | smp-mta ns, NodePort 30880 |

**MTA outbound IP havuzu:**
- 42 active source pool (212.2.200.200-220 + 212.2.203.200-220)
- 5 worker'a partition edilmiş (her worker ~24 IP dummy0 üzerinde)
- 121 toplam dummy0 IP (resmi 42 source + 79 rezerv)
- Policy route table 100 üzerinden 212.2.200.193 gateway'e çıkış

**Egress pool'ları (Lua policy):**
- `warmup` — default, 42 source IP (Dragonfly + Lua static fallback)
- `bulk`, `bulk-2`, `transactional`, `vip`, `reserve` — static Lua fallback (Dragonfly'da tanımlı değil)
- `test` — `src-nodeip` (worker NAT IP, reputation kötü, sadece test)

Detay: `disaster-recovery/04-mta-app.md` + `disaster-recovery/05-lua-policy.md`.

---

## 8. MTA Outbound IP Allocation

### 8.1 Public IP blokları

| Blok | Aralık | Kullanım | Durum |
|------|--------|----------|-------|
| 212.2.200.0/24 | .1-.254 (254 IP) | ~30 IronPort aktif, ~221 boş | Hybrid (IronPort + SMPMTA) |
| 212.2.203.0/24 | .1-.254 (254 IP) | ~30 IronPort aktif, ~221 boş | Hybrid (IronPort + SMPMTA) |
| **TOPLAM** | **508 IP** | — | Faz 3'te tamamı SMPMTA'ya |

**Aktif SMPMTA source pool (Faz 1, 2026-05):** **42 IP**
- `212.2.200.200-220` (21 IP, EHLO `mta200.aka.sm` - `mta220.aka.sm`)
- `212.2.203.200-220` (21 IP, EHLO `mta255.aka.sm` - `mta275.aka.sm` — Lua `+55` offset, DNS dokümanına bak)

### 8.2 Per-worker partition

Cluster'da 5 worker hostNetwork mode'da `bind()` ediyor. Aynı IP iki worker'da
duplicate olursa ARP flap olur (/27 subnet, paylaşımlı VLAN 376). Bu yüzden
her IP **tek bir worker'a** assigned:

| Worker | ens224 GW IP | dummy0 — 212.2.200.x | dummy0 — 212.2.203.x | Toplam |
|--------|--------------|----------------------|----------------------|--------|
| kubw-01 (10.111.73.71) | 212.2.200.194 | 162-171 (10) | 146-158, 162-163 (15) | 25 |
| kubw-02 (10.111.73.72) | 212.2.200.195 | 172-181 (10) | 164-177 (14) | 24 |
| kubw-03 (10.111.73.73) | 212.2.200.196 | 182-190, **200** (10) | 178-190, 194 (14) | 24 |
| kubw-04 (10.111.73.74) | 212.2.200.197 | 201-210 (10) | 195-208 (14) | 24 |
| kubw-05 (10.111.73.75) | 212.2.200.198 | 211-220 (10) | 209-222 (14) | 24 |
| **TOPLAM** | — | **50** | **71** | **121** |

> **121 toplam:** 42 resmi source + 79 rezerv (sonraki phase'lerde kullanılacak).
> Lua policy `local_ips` set'i her worker'da `/proc/net/fib_trie` tarayarak
> sadece kendi IP'lerini pool'a ekler — diğer worker'ların source'larını
> `EADDRNOTAVAIL` ile fail etmek yerine SKIP eder.

### 8.3 Outbound routing

```
kumomta pod (hostNetwork, smp-mta DaemonSet)
   │
   │  source bind: 212.2.200.X (kendi worker'ında dummy0'da olan)
   ▼
[kernel routing decision]
   │  ip rule show:  from 212.2.200.X lookup 100
   ▼
[table 100]
   default via 212.2.200.193 dev ens224
   │
   ▼
[ens224 NIC]  ─── VLAN 376 ───►  Doruk DC public gateway 212.2.200.193
                                          │
                                          ▼
                                       Internet
```

**Gateway:** `212.2.200.193` (Doruk DC)
**VLAN:** 376
**Boot-time setup:** `/usr/local/bin/mta-ips.sh` + `mta-ips.service`
⚠️ Şu an script bozuk (`$i` → `\`), IP'ler ens224'te manuel set edilmiş.
Fix planı: `disaster-recovery/01-vm-network.md` "Bilinen problemler".

### 8.4 EHLO domain mapping

Her source IP'nin kendine ait EHLO hostname'i var. Lua policy
`get_egress_source` bunu otomatik üretir:

| Source name | source_address | EHLO domain |
|-------------|----------------|-------------|
| `src-200-200` | 212.2.200.200 | `mta200.aka.sm` |
| `src-200-N` (N=1..254) | 212.2.200.N | `mta{N}.aka.sm` |
| `src-203-200` | 212.2.203.200 | `mta255.aka.sm` (Lua: `200+55`) |
| `src-203-N` (N=1..254) | 212.2.203.N | `mta{N+55}.aka.sm` |
| `src-nodeip` | NODE_IP env | `mta.aka.sm` (fallback) |

DNS A records aka.sm zonunda kayıtlı (508 entry total, şu an faz 1 = 42 aktif).
Detay: `disaster-recovery/07-dns-ip-allocation.md`.

---

## 9. IP Warm-up & Reputation Strategy

Yeni / soğuk IP'ler ESP (Gmail, Outlook, Yahoo) nezdinde NÖTR reputation taşır.
Tek seferde yüksek hacim → `4xx` deferral → IP block listesine düşer.

### 9.1 Warm-up volume planı (per IP, per day)

| Gün | Volume cap | Aşama |
|-----|-----------|-------|
| 1-7 | 50 → 5.000 (geometric ramp) | Cold-start |
| 8-30 | 5.000 → 50.000 | Warm-up |
| 31+ | Unlimited (ESP policy'sine bağlı) | Hot, production-grade |

> Hesap: Gün 1=50, Gün 2=120, Gün 3=300, Gün 4=720, Gün 5=1.700, Gün 6=4.000, Gün 7=5.000
> (geometric ramp ~2.4× günde, ESP best-practice'leriyle uyumlu)

### 9.2 Otomatizasyon (TSA — Traffic Shaping Automation)

Kumomta TSA (`smpmta-tsa` StatefulSet, 2 replica) volume kararlarını üretir:
- Bekleyen kuyruğu (queue depth) izler
- ESP feedback (4xx/5xx response code'ları) analiz eder
- Per-destination shaping (gmail.com için connection_limit 20, yahoo.com için 10, vs.)
- Anlık güncellemeyi `subscribe`/`publish` HTTP API (port 8008) ile diğer kumomta pod'larına yayar

Mevcut TSA shaping kuralları: `disaster-recovery/05-lua-policy.md` "shaping.toml" bölümü.

### 9.3 Volume tracking (Dragonfly)

Mgmt console günlük gönderim sayacını Dragonfly'da tutar:

```
mta:warmup:volume:warmup:2026-04-16  → "14"   (Redis STRING, int)
mta:warmup:volume:warmup:2026-04-12  → "27"
...
```

UI'da warmup progress chart'ı bunu kullanır. Cap'i aşan gönderimler manuel
deferral'a girer (operator karar verir).

### 9.4 Reputation izleme — KPI'lar

| Metrik | Kaynak | Hedef | Eylem |
|--------|--------|-------|-------|
| Bounce rate (hard) | kumomta `failed_total` (5.x.x bounce) | < %2 | %2 üzeri → suppress + investigation |
| Complaint rate (FBL) | ARF feedback (yetkili FBL'lar) | < %0.1 | %0.1 üzeri → DKIM/content review |
| Block rate | 5xx delivery responses | < %5 | %5 üzeri → IP isolation |
| SBL/SURBL listing | Manuel monitoring (MXToolbox vb.) | 0 | listing → IP geçici çıkar pool'dan |
| DKIM auth pass | Gmail "Show original" | %100 | fail → key sync sorunu (Dragonfly + dosya) |
| SPF auth pass | Aynı | %100 | fail → SPF TXT eksik IP |

Grafana SMP MTA dashboard'da: bounce rate trend, delivery rate, queue depth.
`disaster-recovery/08-observability.md`'ye bak.

### 9.5 IronPort → SMPMTA geçiş planı (faz)

| Faz | İçerik | Durum |
|-----|--------|-------|
| **Faz 1 — Paralel başlangıç** | IronPort aktif (~30 IP), SMPMTA warmup pool (42 IP), boş IP'lerden | ✅ Şu an |
| **Faz 2 — Kademeli devir** | IronPort trafik azalt, SMPMTA IP eklenir. Her IP geçişinde PTR güncellenir | ⏳ |
| **Faz 3 — Tam geçiş** | IronPort kapatılır. 508 IP tamamen SMPMTA'da (bulk + bulk-2 + transactional + vip + warmup + reserve pool'ları aktif) | ⏳ |

**Faz 2/3 için kritik:**
- PTR records `smrtmsg.com` → `aka.sm` (her IP için) — DC network team
- DNS A records `mta1-mta508.aka.sm` tüm 508 IP için tamamlanmalı
- DMARC `aka.sm` `quarantine` → `reject` (warmup tamamlandığında)

---

## 10. MTA Operations Cheatsheet

### 10.1 Mevcut state kontrolleri

```bash
export KUBECONFIG=~/.kube/prod-mta-config

# DaemonSet sağlığı (5 pod, hepsi Running olmalı)
kubectl -n smp-mta get pods -l app=smpmta -o wide

# Queue depth (her worker pod'unda ayrı kuyruğu var)
kubectl -n smp-mta exec daemonset/smpmta -- kcli queue summary

# Per-domain shaping (TSA'dan)
kubectl -n smp-mta exec daemonset/smpmta -- curl -s localhost:8000/api/admin/shaping/v1/get

# Dragonfly key sayısı
kubectl -n smp-mta exec deploy/dragonfly -- \
  redis-cli -a cozavAwEjicDreeezH0D DBSIZE
```

### 10.2 Source ekle / çıkar

**Yeni source IP ekle (UI yerine doğrudan Dragonfly + dummy0):**
```bash
# 1) Worker'da dummy0'a IP ekle (kalıcı: mta-ips.sh'i güncelle + reboot etmeden ip addr add)
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.71
sudo ip addr add 212.2.200.225/32 dev dummy0
sudo ip rule add from 212.2.200.225 table 100

# 2) Dragonfly'a source kaydet
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SET mta:sources:src-200-225 \
  '{"Name":"src-200-225","SourceAddress":"212.2.200.225","EhloDomain":"mta225.aka.sm"}'

# 3) source_list listesine ekle (UI için)
# (operator manuel — JSON array içine "src-200-225" push)

# 4) Pool'a entry ekle (warmup'a)
# (Dragonfly mta:pools:warmup JSON'unu okuyup entries'e ekle, geri yaz)

# 5) DNS A record: mta225.aka.sm → 212.2.200.225
# 6) PTR: 212.2.200.225 → mta225.aka.sm (DC network team)
# 7) SMTP test: nc 212.2.200.225 25 → "220 mta.aka.sm ESMTP"

# Kumomta hot reload — pod restart şart değil (Lua dinamik Dragonfly'ı okuyor)
```

**IP'yi acil çıkar (kötü reputation):**
```bash
# Pool'dan çıkar (entries listesinden sil)
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  GET mta:pools:warmup     # JSON'u kopyala, entries'ten "src-200-X" sil, geri yaz

# VEYA tüm source'u kaldır (sonsuza dek)
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  DEL mta:sources:src-200-X
```

### 10.3 Suppression yönetimi

```bash
# Email adresi suppression ekle (Lua otomatik drop eder, restart gerekmez)
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SADD mta:suppression_list 'user@example.com'

# Suppression list boyutu
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SCARD mta:suppression_list

# Bir adres suppress edilmiş mi
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SISMEMBER mta:suppression_list 'user@example.com'

# Mgmt console UI: http://10.111.73.71:30880/suppression (admin / SmMta2027!Admin)
```

### 10.4 From/Recipient blocking

```bash
# Sender block (Lua smtp_server_mail_from hook'unda kumo.reject(550, ...))
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SET mta:blocked:from:spam@bad.com 1

# Recipient block (Lua smtp_server_rcpt_to)
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SET mta:blocked:recipient:test@example.com 1

# Mgmt console UI: http://10.111.73.71:30880/blocking
```

### 10.5 Tenant routing (X-Tenant header → pool)

```bash
# Yeni tenant'ı transactional pool'una bağla
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SET mta:account:pool:acme-corp transactional

# Default tenant pool (X-Tenant header yoksa)
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SET mta:account:pool:default warmup
```

### 10.6 Reputation isolation (recipient domain → özel pool)

```bash
# Gmail'e gönderilen tüm mail VIP pool'undan
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SET mta:isolated:domain:gmail.com vip
```

### 10.7 Per-domain shaping override

```bash
# Outlook'a max 50/s, connection_limit 5, TLS required
kubectl -n smp-mta exec deploy/dragonfly -- redis-cli -a 'cozavAwEjicDreeezH0D' \
  SET mta:shaping:outlook.com \
  '{"maxConnectionRate":"50/s","connectionLimit":5,"maxMessageRate":"500/s","tlsPolicy":"Required"}'
```

### 10.8 Log inceleme

```bash
# Kumomta pod logs (worker bazlı)
kubectl -n smp-mta logs daemonset/smpmta --tail=200 -f

# Belirli pod
kubectl -n smp-mta logs smpmta-xxxxx -c smpmta -f

# Log dosyaları host'ta (her worker'da ayrı, smpmta-spool-pv hostPath)
ssh -i ~/.ssh/prod-mta-thor thor@10.111.73.71 'sudo tail -f /var/log/kumomta/*.log'

# Kibana (eğer Filebeat kuruluysa — şu an YOK, open task)
# http://10.111.73.71:30602 → kumomta-* index
```

### 10.9 Acil müdahale

```bash
# Tüm MTA pod'ları rolling restart (Lua policy reload, queue durmaz)
kubectl -n smp-mta rollout restart daemonset/smpmta

# TSA restart (shaping kurallar reload)
kubectl -n smp-mta rollout restart statefulset/smpmta-tsa

# Dragonfly restart (data PV'de kalır, snapshot recovery)
kubectl -n smp-mta rollout restart deploy/dragonfly

# Mgmt console restart (UI down olur, MTA etkilenmez)
kubectl -n smp-mta rollout restart deploy/smp-mta-management

# Acil tüm trafiği durdur (NetworkPolicy drop)
# (open task: NetworkPolicy template smp-mta chart'ında yok)
```

---

## 11. Observability

| Servis | URL (NodePort) | Versiyon |
|--------|----------------|----------|
| Grafana | http://10.111.73.71:32080 | kube-prometheus-stack v82.17.0 |
| Prometheus | http://10.111.73.71:31777 | v3.10.0 |
| Elasticsearch | http://10.111.73.71:30909 | 8.18.0 (ECK 3.3.2) |
| Kibana | http://10.111.73.71:30602 | 8.18.0 |
| Jaeger | http://10.111.73.71:31388 | 2.16.0 |
| OTel Collector | gRPC 31600 / HTTP 30525 | 0.147.0 |
| Hubble UI | http://10.111.73.71:31235 | v1.19.1 |

### Grafana SMP Dashboards (SmartMessage folder)
- SmartMessage - MTA
- SMP Dragonfly
- Nginx API Gateway

---

## 12. DNS & Email Authentication

| Tip | Host | Durum |
|-----|------|-------|
| A | mta1-mta508.aka.sm | ⏳ Faz 1 (sadece aktif 42 IP için, geri kalan IronPort geçişinden sonra) |
| A | mx.aka.sm → 45.145.21.148 | ✅ Bounce MX |
| MX | b.aka.sm → mx.aka.sm | ✅ |
| MX | aka.sm → mx.aka.sm | ✅ |
| SPF | aka.sm + spf.aka.sm + b.aka.sm | ✅ `v=spf1 ip4:212.2.200.0/24 ip4:212.2.203.0/24 -all` |
| DKIM | default._domainkey.aka.sm | ✅ (Dragonfly + dosya sistem senkron) |
| DMARC | _dmarc.aka.sm | ✅ quarantine (warmup sonrası `reject`) |
| **PTR** | **212.2.200.X / 212.2.203.X** | ⚠️ **PENDING** — DC ekibi (smrtmsg.com → aka.sm) |

Detay: `disaster-recovery/07-dns-ip-allocation.md`.

---

## 13. Operational Documentation

| Konu | Dosya |
|------|-------|
| VM envanteri + OS erişim | `PROD-MTA-VM-INVENTORY.md` |
| Servis credential'ları | `PROD-MTA-ACCESS.md` |
| Disaster recovery — VM/network/OS/cluster (infra) | `disaster-recovery/01-vm-network.md`, `02-vm-os.md`, `03-k8s-cluster.md` |
| Disaster recovery — workload (MTA app + Lua + Dragonfly + DNS + observability) | `disaster-recovery/04-mta-app.md`, `05-lua-policy.md`, `06-dragonfly-schema.md`, `07-dns-ip-allocation.md`, `08-observability.md` |
| State backup (2026-05-11) | `backups/2026-05-11/` (k8s + vm-master + vm-workers) |
| Chrome bookmark script | `open-bookmarks.ps1` |
| Helm chart kaynak | `smp-helm/customers/prod-mta/` (values + ApplicationSet manifests) |

---

## 14. Pending / Open Items

| # | Konu | Sahip | Hedef |
|---|------|-------|-------|
| 1 | **PTR records aka.sm geçişi** (smrtmsg.com → aka.sm) | DC network team | Email deliverability blocker |
| 2 | **mta-ips.sh düzeltme** (5 worker'da `$i` yerine `\` var) | Operator | Reboot riski azaltma |
| 3 | **3-master HA** (şu an tek master, kube-vip yok) | Operator | SPOF azaltma |
| 4 | **ArgoCD bootstrap** (helm direct deploy → GitOps). 4 helm release adoption gerekir (smp-mta zaten ApplicationSet'i var ama automated sync KAPALI; kube-prometheus + elastic-operator + jaeger + otel-collector için ApplicationSet ve `customers/prod-mta/values/*.yaml` + `smp-observability/values-*-prod-mta.yaml` yazılmalı — live state ile drift olmaması için her release'in mevcut helm values'ı baseline alınmalı). | Operator | Sonraki tier |
| 5 | **Vault PKI** (cert_provider: static → vault) | Operator | TLS certificate rotation |
| 6 | **Filebeat / Fluent Bit** (kumomta log → Elasticsearch) | Operator | Log centralization |
| 7 | **Alertmanager kuralları** (MTA-spesifik alert'ler) | Operator | Proaktif izleme |
| 8 | **DKIM key off-cluster backup** | Operator | Reputation kayıp riski |

---

## 15. Change Log

| Tarih | Değişiklik |
|-------|-----------|
| 2026-05-11 | DR docs + backup + 3 Grafana dashboard + customer tree (smp-ansible + smp-helm) ilk versiyonu |
| 2026-05-10 | Cilium HelmChartConfig fix (k8sServiceHost + dashboards.namespace) |
| 2026-04-07 | Cluster rebuild — 5 worker provisioned |
