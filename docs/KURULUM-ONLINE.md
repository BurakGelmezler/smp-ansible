# Online (GHCR) Kurulum

İnternet erişimi olan ortamlarda (SM iç dev/uat veya egress'i olan müşteri)
SmartMessage Platform kurulumu.

> **Yapı, offline kurulumla AYNIDIR.** Tier sırası (VM → RKE2 → smp-sre+Vault →
> data → ArgoCD) her iki modda da birebir aynıdır — **tek fark artifact'ların
> nereden indiğidir.** Online'da artifact'lar doğrudan `ghcr.io/smartmessage`'dan
> gelir; hiçbir Harbor/bundle/mirror kurmana gerek yoktur.
>
> Offline (air-gap) için: [`KURULUM-OFFLINE.md`](KURULUM-OFFLINE.md).
> Detaylı tier-by-tier runbook: [`INSTALL-ORDER.md`](INSTALL-ORDER.md).

---

## 1. Operatör iş istasyonu (smp-sre'den ÖNCE)

Tier 0–1 senin kendi makinenden koşar (K8s/smp-sre henüz yok). Kur ve hazırla —
detay: [`INSTALL-ORDER.md` → "Tier 0 öncesi"](INSTALL-ORDER.md):

```bash
# Toolchain: ansible-core>=2.14, kubectl, helm, vault CLI, git, jq
git clone https://github.com/smartmessage/smp-ansible && cd smp-ansible
ansible-galaxy collection install -r requirements.yml
# SSH key + ansible-vault parola dosyası + GHCR PAT (vault.yml) + inventory
scripts/inject-inventory.sh <env>     # server_ips.json → inventory/<env>/
```

## 2. Tek online gereksinim: GHCR PAT

**Tek kaynak ilkesi:** SM artifact'ları daima internal mirror'dan iner —
online'da bu **bizim GHCR**'imizdir (`ghcr.io/smartmessage`). `use_internal_mirror`
zaten `registries.yml`'de `true` pinli ve `artifact_base_url` varsayılan olarak
GHCR'dir; **online'da ekstra hiçbir şey set etmene gerek yok.** Online ↔ offline
farkı sadece `artifact_base_url`'dür (offline'da Harbor'a override edilir).

SMP GHCR paketleri **private** olduğu için tek gereksinim `read:packages` yetkili
bir GitHub PAT. `customers/<env>/group_vars/all/main.yml` (minimal):

```yaml
# artifact_base_url: ghcr.io/smartmessage   ← varsayılan, online'da DOKUNMA
artifact_registry_username: "x"                                       # GHCR username'i yok sayar
artifact_registry_password: "{{ vault_artifact_registry_password }}"  # GitHub PAT, read:packages
```

OS paketleri (BaseOS/AppStream + dnf) bu ortamın kendi OS repo'larından gelir
(`os_mirror_base` set edilmezse internet/Rocky mirror; tam kilitli ortamda
müşteri OS mirror'ı).

## 3. Tier'ları sırayla koş (yapı = offline ile aynı)

Tam komutlar ve açıklamalar: **[`INSTALL-ORDER.md`](INSTALL-ORDER.md)**.

| Tier | Ne | Nereden koşar |
|------|----|----|
| 0 | VM sıkılaştırma (`vm-bootstrap.yml`) | operatör iş istasyonu |
| 1 | RKE2 Kubernetes (`kubernetes.yml`) | operatör iş istasyonu |
| 2 | smp-sre pod + Vault HA + Vault bootstrap | 2.1/2.2 iş istasyonu, 2.3+ smp-sre pod içinden |
| 3 | Data layer (`site.yml`) | smp-sre pod içinden |
| 4 | API Gateway + ArgoCD app-of-apps | smp-sre pod (veya iş istasyonu) |

## 4. Doğrulama

Dry-run çıktısında artifact task'larında registry'nin
`ghcr.io/smartmessage/<pkg>:<sürüm>` olduğunu doğrula (internete tek çıkış GHCR'dır;
upstream değil).
