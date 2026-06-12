# Offline (Air-Gap) Kurulum

İnternet erişimi olmayan müşteri ortamlarında SmartMessage Platform kurulumu.

> **Yapı, online kurulumla AYNIDIR.** Tier sırası (VM → RKE2 → smp-sre+Vault →
> data → ArgoCD) birebir aynıdır — **tek fark artifact'ların nereden indiğidir.**
> Offline'da artifact'lar müşterinin kendi **Harbor + yum sunucusu + Rocky OS
> mirror'undan** gelir; bu yüzden tier'lardan ÖNCE bundle'ı oraya çekmen gerekir.
>
> Online için: [`KURULUM-ONLINE.md`](KURULUM-ONLINE.md).
> Detaylı tier-by-tier runbook: [`INSTALL-ORDER.md`](INSTALL-ORDER.md).

---

## A. Bundle'ı müşteri registry'lerine çek (online ek adım)

Detaylı adım adım (oras pull → reassemble → push):
**[platform-artifacts `docs/customer-air-gapped-setup.md`](https://github.com/smartmessage/platform-artifacts/blob/main/docs/customer-air-gapped-setup.md)**.

Özet:
1. İnternete açık jump host'ta `oras pull ghcr.io/smartmessage/airgap-bundle/<cat>:2.14.5` (4 kategori).
2. Bundle'ı offline tarafa taşı, `reassemble-bundle.sh` ile birleştir.
3. `customer-push-to-harbor.sh` ile **Harbor** (image + chart + generic OCI) +
   **yum sunucusu** (RPM) hedeflerine push et.
4. Stok **Rocky OS mirror'ını** (BaseOS/AppStream/CRB) müşteri sağlar (bundle içermez).

## B. smp-ansible'ı internal-mirror moduna al

Online'a göre **tek fark `artifact_base_url`'i Harbor'a çevirmek** (+ vendor yum
ve stok OS mirror'larını vermek). `use_internal_mirror` zaten `true` pinli — set
etmene gerek yok. `customers/<ad>/group_vars/all/main.yml`:

```yaml
# Online'da GHCR olan bu değer offline'da müşteri Harbor'ına çevrilir:
artifact_base_url:        "harbor.customer.local/smp"   # ← TEK kritik fark
product_image_registry:   "harbor.customer.local/smp"
component_image_registry: "harbor.customer.local/smp"
apache_mirror_base:       "harbor.customer.local/smp"
artifact_registry_username: "robot$smp-pull"
artifact_registry_password: "{{ vault_artifact_registry_password }}"
# Vendor RPM (yum) + stok OS repoları (BaseOS/AppStream/CRB) — müşteri mirror'ları:
yum_mirror_base:   "https://yumserver.customer.local/smp-v2.14.5"
os_mirror_base:    "https://rockymirror.customer.local/rocky/9"
```

> **ArgoCD repoURL:** Application manifest'leri `github.com/smartmessage/smp-helm`'i
> sabit tutar. Air-gap cluster ulaşamaz → `smp-helm`'i iç Git'e mirror'la ve
> `customers/<ad>/smp-delivery/*.yaml`'daki `repoURL`'i o iç mirror'a çevir.

## C. Tier'ları sırayla koş (yapı = online ile aynı)

Tam komutlar: **[`INSTALL-ORDER.md`](INSTALL-ORDER.md)** (online ile birebir aynı
sıra; sadece artifact'lar artık müşteri registry'lerinden iner).

| Tier | Ne | Nereden koşar |
|------|----|----|
| 0 | VM sıkılaştırma | operatör iş istasyonu |
| 1 | RKE2 Kubernetes | operatör iş istasyonu |
| 2 | smp-sre + Vault HA + bootstrap | 2.1/2.2 iş istasyonu, 2.3+ smp-sre pod |
| 3 | Data layer | smp-sre pod |
| 4 | API Gateway + ArgoCD | smp-sre pod |

## D. Doğrulama

İnternet trafiği **sıfır** olmalı: `iptables -L OUTPUT` / egress firewall ile
doğrula. `dnf repolist enabled` → `smp-vendor-*` repoları `yum_mirror_base`'e,
artifact task'ları Harbor'a işaret etmeli (GHCR'a değil).
