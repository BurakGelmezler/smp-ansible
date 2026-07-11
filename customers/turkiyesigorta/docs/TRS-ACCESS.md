# Türkiye Sigorta (MIP) — Technical Operator Access (PROD + TEST)

**Rendered:** 2026-07-11 (hand-authored — live'dan doğrulandı)
**Customer:** `turkiyesigorta`
**Env:** `prod` + `test/uat`
**Inventory:** `customers/turkiyesigorta/`

> **ÖNEMLİ — bu müşteri farklı.** Her iki cluster da Türkiye Sigorta'nın kendi
> **kubeadm** kurulumudur (RKE2 değil; bizim Vault/Longhorn/kube-vip stack'i YOK).
> Biz **operate** ediyoruz. Erişim tamamen **Delinea PAM** üzerinden, **recorded**.
>
> **PAROLA POLİTİKASI:** Bu dosyada plaintext parola YOKTUR (repo paylaşımlı;
> ZRH/ALB dahil tüm ACCESS dokümanları aynı kuralda). Parolalar **PAM secret'ında**
> (launch sırasında enjekte, gösterilmez) ve VPN/OTP'de. Kullanıcı adları, URL'ler,
> secret ID'leri ve yöntem aşağıda tam; parolayı PAM'den / password-manager'dan al.

---

## 0. Erişim zinciri (özet — her iki ortam ortak)

```
1) VPN         FortiClient → https://vpn.turkiyesigorta.com.tr/support
               user D0790  ·  OTP → Burak Durmaz'a düşer
2) PAM proxy   ssh D0790@trs.local@W1-PAMDE01.trs.local        (172.18.240.10)
               → DelTTY prompt:  [D0790@172.18.240.10 ~] $
3) launch      DelTTY içinde secret-ID ile hedefe atla:
                 launch 860   → PROD SRE (mipsre01,   172.18.248.135)
                 launch 791   → TEST SRE (l1-mipsre01-t)
4) kubectl     ext_c.smart'ta sudo NOPASSWD:ALL var; kubeconfig /root/.kube/config
                 PROD: sudo kubectl --kubeconfig /root/.kube/config get nodes
                 TEST: sudo /usr/local/bin/kubectl --kubeconfig /root/.kube/config get nodes
```

### PAM secret ID haritası (DelTTY `search <kelime>` ile bulunur)

| Secret ID | Ad | User | Hedef | Ortam |
|-----------|-----|------|-------|-------|
| **860** | `L1-MIPSRE01-PROD` | ext_c.smart | `mipsre01` (172.18.248.135) | **PROD** |
| **791** | `ext_c.smart - L1-MIPSRE01` | ext_c.smart | `l1-mipsre01-t` | **TEST** |
| 802 | `ext_c.smart2 - L1-MIPSRE01` | ext_c.smart2 | l1-mipsre01-t | TEST (alt hesap) |
| 839 | `W1-MIPUTIL01-PROD` | — | Windows util (172.18.248.138) | PROD |

> DelTTY komutları: `search <kelime>`, `launch <id>`, `cat`, `man`, `exit`.
> `search PROD` → 23 -PROD secret; `search MIP` → 46; `search SRE` → 3.

---

## 1. Operatör otomasyonu (Claude / arka planda kubectl) — EN ÖNEMLİSİ

Hedef: parolayı **bir kez** operatör girer, sonrası arka planda otomatik sürülür.

**`ControlMaster` ÇALIŞMAZ.** PAM mux'ı ilk kanaldan sonra ikinci kanalı
`Broken pipe` ile düşürür (`mux_client_request_session: read from master failed`).
Bu yüzden **tmux** ile tek kalıcı oturum tutulur, `send-keys` ile beslenir:

```bash
# 1) tmux'ta SSH oturumu aç (arka planda, parola bekler)
/opt/homebrew/bin/tmux new-session -d -s tspam 'ssh D0790@trs.local@W1-PAMDE01.trs.local'

# 2) OPERATÖR bir kez parolayı girer (Claude giremez):
/opt/homebrew/bin/tmux attach -t tspam         # PAM parolasını yaz, sonra Ctrl-B D (detach)

# 3) Arka planda hedefe launch + komut (Claude bunu Bash ile yapar):
T=/opt/homebrew/bin/tmux
$T send-keys -t tspam:0.0 -l 'launch 860'; $T send-keys -t tspam:0.0 Enter      # PROD (test için 791)
$T send-keys -t tspam:0.0 -l 'sudo kubectl --kubeconfig /root/.kube/config get pods -A'
$T send-keys -t tspam:0.0 Enter
$T capture-pane -t tspam:0.0 -p -J | tail -40                                    # çıktıyı oku
```

Notlar:
- Komutlar `send-keys -l` (literal) + ayrı `Enter` ile gönderilir; parantez `( )`
  içeren komutlar bash'i bozar → dosyaya yazıp çalıştır ya da parantezden kaçın.
- Oturum **recorded**; PROD'da sadece read-only (get/describe/logs). Değişiklik → önce konuş.
- `ext_c.smart` parolası **2 günde bir expire** (launch sonrası uyarı verir).
- RDP launcher'ları (PuTTY/MobaXTerm via RDS) Mac'te ek RDP-client ister + yavaş;
  DelTTY SSH-proxy yolu tercih edilir. Secret detayında **parola gösterilmez**
  (hide-launcher-password) → doğrudan SSH / ControlMaster imkânsız → tmux şart.

---

## 2. PROD cluster (secret 860 → mipsre01)

| Key | Value |
|-----|-------|
| K8s | kubeadm `v1.30.4` · RHEL 9.8 · containerd 1.7.21 |
| API server | `https://172.18.248.116:6443` |
| Pod / Svc CIDR | `10.183.64.0/18` / `10.183.0.0/18` · subnet `172.18.248.0/24` |
| Nodes | 3 master (node1-3, `.116/.117/.118`, 16vCPU/64G) + 5 worker (node4-8, `.119–.123`, 32vCPU/125G) |
| Ingress | ingress-nginx NodePort **30443/30080**, node7 |
| ns `smp` | **AKTİF 2.12.x** (142 pod) |
| ns `smartmessage` | ESKİ 2.11.x legacy |
| ArgoCD | ❌ yok (müşteri-yönetimli) |

**Ingress hostları:** `smp-api` / `smp-ui.turkiyesigorta.com.tr` → VIP `172.17.40.69`;
`duyuru.turkiyesigorta.com.tr` (external) → VIP `172.17.40.61`.

**Data (dış VM, 172.18.248.0/24):** Mongo RS `.130/.131/.132:27017` · Redis Sentinel
`.127/.128/.129:26379` · RabbitMQ VIP `.239:5672`. **MSSQL** (müşteri, AG listener)
`TS3402-GLBLST3.trs.local` = `172.18.247.43:1433`.

Diyagram: `TRS-Topology.svg` · VM detayı: `TRS-VM-INVENTORY.md`.

---

## 3. TEST/UAT cluster (secret 791 → l1-mipsre01-t)

> **Virgosol/Loadmance 800-CU perf testi BU ortamda koştu** (`api-test…`).
> PROD'dan tamamen ayrı cluster + data. Kaynaklar prod'un altında (test-boyut).

| Key | Value |
|-----|-------|
| K8s | kubeadm `v1.30.4` · RHEL 9.8 |
| API server | `https://172.17.53.16:6443` |
| Pod / Svc CIDR | `10.182.64.0/18` / `10.182.0.0/18` · subnet `172.17.53.0/24` |
| Nodes | 3 master (node1-3, `.16/.17/.18`, 8vCPU/16G) + 3 worker (node4-6, `.19/.20/.21`, 16vCPU/32G) |
| Ingress | ingress-nginx (ns ingress-man) |
| ns `smp` | 2.12.x (49 pod) |
| ns `smartmessage` + `smartmessage2` | legacy/ikinci |
| ArgoCD | ✅ **VAR** (ns `argocd`) — prod'dan farklı, GitOps kullanılıyor |
| kubectl yolu | `/usr/local/bin/kubectl` (PATH'te değil, tam yol ver) |

**Ingress / VIP hostları:**
- `api-test.turkiyesigorta.com.tr` → **172.17.50.107** (perf-test hedefi)
- `smptest-api` / `smptest-ui` / `iletitest.turkiyesigorta.com.tr` → **172.17.50.160**

**Data (tek-node, 172.17.53.0/24 — prod HA'nın aksine):**
- MongoDB `172.17.53.24:27017` (tek node)
- Redis `172.17.53.23:6379` (standalone — Sentinel DEĞİL)
- RabbitMQ `172.17.53.22:5672` (tek node)
- **MSSQL** (müşteri) `TS3402-MSSQLTST.trs.local` = `172.18.247.41:1433`

Diyagram: `TRS-TEST-Topology.svg`.

---

## 4. Credentials (özet — parola PAM/OTP'de)

| Ne | User | Nerede |
|----|------|--------|
| VPN | `D0790` | FortiClient parola + OTP (→ Burak Durmaz). Repo'da YOK. |
| PAM DelTTY | `D0790@trs.local` | PAM parola. Repo'da YOK. |
| SRE launch (prod) | `ext_c.smart` | PAM secret **860**, launch ile enjekte (gösterilmez) |
| SRE launch (test) | `ext_c.smart` | PAM secret **791** |
| Data-layer (Mongo/Redis/Rabbit) | root / redis / smartmessage | müşteri Vault yok → k8s Secret + eski `clients/…CUSTOMER-ENVIRONMENT.md`. Repo'da parola tutulmaz; ansible `group_vars/all/vault.yml` (ansible-vault) altına konur. |
| MSSQL | (connection-string'te) | k8s Secret (ns smp). Repo'da YOK. |

---

## 5. Notlar

- Perf-test hata deseni (503/504/NoHttpResponse + identity 429) TEST ortamında;
  kök-neden için bu cluster'a (secret 791) bakılır — PROD değil.
- İki ortamda da `smp` (2.12.x aktif) + `smartmessage` legacy yan yana; test'te ek
  `smartmessage2` ve `argocd` var.
- DB her ikisinde de **MSSQL / SQL Server** (`server=…;database=…`), Oracle DEĞİL —
  eski `clients/` doc'undaki "Oracle 1521" güncel değil.
