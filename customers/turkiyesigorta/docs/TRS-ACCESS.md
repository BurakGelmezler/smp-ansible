# Türkiye Sigorta (MIP) — Technical Operator Access

**Rendered:** 2026-07-11 (hand-authored — live'dan doğrulandı)
**Customer:** `turkiyesigorta`
**Env:** `prod`
**Inventory:** `customers/turkiyesigorta/`

> **ÖNEMLİ — bu müşteri farklı.** SmartMessage bu cluster'ı **provision etmedi**;
> Türkiye Sigorta'nın kendi kurduğu **kubeadm** cluster'ıdır (RKE2 değil, bizim
> Vault/Longhorn/kube-vip stack'i YOK). Biz sadece **operate** ediyoruz. Erişim
> **Delinea PAM** üzerinden, recorded oturumlarla. Bu dosyada **parola YOKTUR** —
> PAM ve müşteri Vault'tan alınır.

---

## 0. Status (2026-07-11 live)

| Bileşen | Durum |
|---------|-------|
| K8s cluster (3 master + 5 worker, kubeadm `v1.30.4`) | ✅ Çalışıyor |
| OS / kernel | RHEL 9.8 (Plow) · `5.14.0-687.15.1.el9_8` |
| Container runtime | containerd 1.7.21 |
| CNI | (cluster-owned) · pod CIDR `10.183.64.0/18`, svc CIDR `10.183.0.0/18` |
| Ingress | ingress-nginx · NodePort **30443/30080** (node7) |
| ns `smp` | ✅ **AKTİF — 2.12.x** (142 pod) |
| ns `smartmessage` | ⚠️ **ESKİ/legacy — 2.11.2/2.11.7** hâlâ ayakta |
| APM | Instana agent (`instana-agent` ns) |
| Storage | `nfs-client` (RWX) — müşteri NFS |
| Vault / ArgoCD | ❌ Yok (müşteri GitOps/secret akışı kullanmıyor) |

---

## 1. Erişim zinciri (PAM → SRE → cluster)

Doğrudan SSH **yok**; her şey PAM SSH-proxy (DelTTY) üzerinden ve **recorded**.

1. **VPN:** FortiClient → `vpn.turkiyesigorta.com.tr` (kullanıcı `D0790`, OTP → Burak Durmaz).
2. **PAM SSH-proxy'ye bağlan:**
   ```bash
   ssh D0790@trs.local@W1-PAMDE01.trs.local   # 172.18.240.10
   ```
   Parola girilince `DelTTY` prompt'u gelir (`[D0790@172.18.240.10 ~] $`).
3. **Hedef makineye launch:** DelTTY içinde secret ID ile:
   ```
   launch 860        # secret 860 = L1-MIPSRE01-PROD  → mipsre01 (172.18.248.135)
   ```
   → `ext_c.smart@...mipsre01` shell. Oturum kaydedilir. Parola 2 günde bir expire.
4. **kubectl:** `ext_c.smart`'ta kubeconfig **yok** ama `sudo NOPASSWD:ALL` var →
   ```bash
   sudo kubectl --kubeconfig /root/.kube/config get nodes -o wide
   ```

### 1.1 Arka planda otomasyon (operatör Mac)

PAM mux'ı `ControlMaster`'ı ilk kanaldan sonra düşürür (broken-pipe) → **ControlMaster
KULLANMA**. Bunun yerine `tmux` ile oturumu açık tut, `send-keys` ile besle:

```bash
tmux new-session -d -s tspam 'ssh D0790@trs.local@W1-PAMDE01.trs.local'
tmux attach -t tspam          # parolayı ELLE gir, sonra detach (Ctrl-B D)
# arka planda:
tmux send-keys -t tspam:0.0 -l 'launch 860'; tmux send-keys -t tspam:0.0 Enter
```

> RDP launcher'ları (PuTTY/MobaXTerm via RDS) Mac'te ek RDP-client ister ve yavaş;
> DelTTY SSH-proxy yolu tercih edilir. Secret detayında **parola gösterilmez**
> (hide-launcher-password politikası) → doğrudan SSH / ControlMaster imkânsız.

---

## 2. Nodes

### 2.1 K8s Control Plane (3 master · 16 vCPU / 64 GB)

| Host (PAM) | k8s adı | IP | Not |
|------------|---------|-----|-----|
| `L1-MIPK8SMST01` | node1 | `172.18.248.116` | control-plane · API `:6443` |
| `L1-MIPK8SMST02` | node2 | `172.18.248.117` | control-plane |
| `L1-MIPK8SMST03` | node3 | `172.18.248.118` | control-plane |

### 2.2 K8s Workers (5 worker · 32 vCPU / 128 GB)

| Host (PAM) | k8s adı | IP | Not |
|------------|---------|-----|-----|
| `L1-MIPK8SWRK01` | node4 | `172.18.248.119` | ~42 pod |
| `L1-MIPK8SWRK02` | node5 | `172.18.248.120` | ~40 pod |
| `L1-MIPK8SWRK03` | node6 | `172.18.248.121` | ~33 pod |
| `L1-MIPK8SWRK04` | node7 | `172.18.248.122` | ~33 pod · **ingress-nginx** burada |
| `L1-MIPK8SWRK05` | node8 | `172.18.248.123` | ~7 pod |

### 2.3 Data layer (dış VM'ler)

| Group | Hostlar | IP |
|-------|---------|-----|
| `mongodb` (RS `smp-rs-prod` benzeri) | `L1-MIPMNGDB01/02/03` | `172.18.248.130 / .131 / .132` :27017 |
| `redis` (Sentinel) | `L1-MIPRDS01/02/03` | `172.18.248.127 / .128 / .129` :26379 |
| `rabbitmq` (cluster) | `L1-MIPRBTMQ01/02/03` | VIP `172.18.248.239` :5672 |
| `mssql` (müşteri-yönetimli, AG listener) | `TS3402-GLBLST3.trs.local` | `172.18.247.43` :1433 — SmartMessage yönetmiyor |

### 2.4 Edge / yönetim

| Rol | Host | IP |
|-----|------|-----|
| API gateway | `L1-MIPAPIGW01/02` | (DNS'te yok) |
| Reverse proxy | `L1-MIPPRXY01/02` | (DNS'te yok) |
| SRE jump | `L1-MIPSRE01` | `172.18.248.135` (secret 860) |
| Util (Windows) | `W1-MIPUTIL01` | `172.18.248.138` (secret 839) |
| PAM | `W1-PAMDE01` | `172.18.240.10` |

---

## 3. Ingress / dış erişim

ingress-nginx NodePort **30443** (443) / **30080** (80), node7 üstünde.

| Hostname | VIP | Backend (ns smp) |
|----------|-----|------------------|
| `smp-api.turkiyesigorta.com.tr` | `172.17.40.69` | smp-common-api (+ identity/otp/router path-rewrite) |
| `smp-ui.turkiyesigorta.com.tr` | `172.17.40.69` | ui / smp-router-ui |
| `duyuru.turkiyesigorta.com.tr` (external) | `172.17.40.61` | smp-common-api |

---

## 4. Credentials

- **PAM/VPN:** `D0790` + OTP (Burak Durmaz). Secret parolaları PAM'de gösterilmez;
  yalnızca `launch <id>` ile enjekte edilir.
- **Data-layer parolaları:** müşteri Vault'u yok → configmap/secret + eski
  `clients/turkiyesigorta/CUSTOMER-ENVIRONMENT.md`'de (Mongo `root`, Rabbit
  `smartmessage`, Redis `redis`). Parolalar burada TUTULMAZ — repo'da
  `group_vars/all/vault.yml` (ansible-vault) altına konur.
- **DB:** SmartMessage app'leri **MSSQL / SQL Server**'a bağlanıyor
  (`server=TS3402-GLBLST3.trs.local;...;database=smp*` — ns smp configmap,
  2026-07-11). Eski doc'taki "Oracle `dbosmartmessage01:1521`" **güncel değil**.

---

## 5. Notlar

- Perf testi (Virgosol/Loadmance, 13.05.2026) **`api-test.turkiyesigorta.com.tr`**
  yani **UAT/test** ortamında koşmuş — bu PROD cluster'dan AYRI. 800-CU hata
  analizinde o ortamın kendi cluster'ına da bakılmalı.
- İki namespace yan yana: `smp` (2.12.x) + `smartmessage` (2.11.x). Aynı 8 node'da
  iki sürüm kaynak paylaşıyor.
- Topoloji diyagramı: `TRS-Topology.svg`. VM donanım detayı: `TRS-VM-INVENTORY.md`.
