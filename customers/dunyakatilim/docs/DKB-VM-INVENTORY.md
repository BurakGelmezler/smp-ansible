# Dünya Katılım Bankası (DKB) — VM Inventory (SKELETON)

**Status:** İSKELET (2026-07-30) — gerçek VM değerleri müşteriden gelince doldurulacak.
**Mode:** basic (single-node) · **K8s:** OpenShift (müşteri-kurulu, SmartMessage provision etmez).

## Bilinen (smp-helm `customers/dunyakatilim/` README'den — doğrulanacak)

| Rol | Host | IP | Not |
|-----|------|----|----|
| RabbitMQ (tek node) | `dkb-y-rbmq-01` | `10.165.20.64` | smp-helm README; ⚠ TODO_DKB doğrula |
| MSSQL (harici) | — | `10.165.41.105` | SmartMessage yönetmez (müşteri) |
| Harbor (registry) | — | `harbor.dunyakatilim.local` | pull-through proxy → GHCR |

## TODO_DKB (müşteri verecek)

- **OpenShift** control-plane + worker node IP'leri + API/VIP endpoint
- **MongoDB** (tek node) IP + disk mount noktası
- **Redis** (tek node) IP + disk mount noktası
- **Domain:** `smp-{api,app,r,cdn}-test.dunyakatilim.com.tr`
- **Ağ:** iç subnet (`TODO_DKB_INTERNAL_SUBNET`) + VPN egress IP (`TODO_DKB_VPN_EGRESS_IP`)
- **ES:** host / port / user · **Vault:** root token · **Slack:** webhook URL
- **Harbor:** robot user + password

> Hostname standardı: `DKB-Y-XXXX-NN` (Y = DKB DC). data.yml/k8s.yml'deki
> `dkb-y-*` host adlarını gerçek envanterle eşleştir.
