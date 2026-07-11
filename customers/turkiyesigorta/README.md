# Türkiye Sigorta (MIP) — Ansible Customer Folder

Türkiye Sigorta PROD ortamına ait envanter ve dokümantasyon. Eski yapı
`clients/turkiyesigorta` (monolitik per-customer helm chart) idi; yeni düzen
`dev`/`zurich` şablonundadır.

> **Bu müşteri özel:** cluster **müşteri-ownlı kubeadm** (RKE2 değil). SmartMessage
> provision etmez; yalnızca operate + data-layer. Erişim **PAM DelTTY** üzerinden
> (bkz. `docs/TRS-ACCESS.md`). `manage_kubernetes: false`.

```
customers/turkiyesigorta/
├── data.yml                     ← Mongo / Redis / Rabbit envanteri (MSSQL harici)
├── k8s.yml                      ← 3 master + 5 worker (REFERENCE ONLY, site.yml koşulmaz)
├── group_vars/all/
│   ├── main.yml                 ← non-sensitive değişkenler
│   └── vault.yml                ← ansible-vault (TODO: parolalar — henüz yok)
└── docs/
    ├── TRS-ACCESS.md            ← PAM erişim zinciri + node/servis tablosu
    ├── TRS-VM-INVENTORY.md      ← VM donanım envanteri
    └── TRS-Topology.svg         ← topoloji diyagramı
```

## Erişim (özet)

```bash
# 1) VPN (FortiClient): vpn.turkiyesigorta.com.tr  (D0790 + OTP → Burak Durmaz)
# 2) PAM SSH-proxy:
ssh D0790@trs.local@W1-PAMDE01.trs.local        # 172.18.240.10 (DelTTY)
# 3) DelTTY içinde:
launch 860                                        # -> mipsre01 (172.18.248.135)
# 4) kubectl:
sudo kubectl --kubeconfig /root/.kube/config get nodes -o wide
```

Detay + arka planda otomasyon (tmux) için `docs/TRS-ACCESS.md §1`.

## Kalan işler (TODO)

- [ ] `group_vars/all/vault.yml` — Mongo/Redis/Rabbit parolaları (ansible-vault).
- [ ] Data VM donanım değerleri (`TRS-VM-INVENTORY.md` `?` alanları) — launch ile ölç.
- [ ] RabbitMQ per-node IP'leri (şu an hepsi VIP `.239`).
- [ ] MSSQL per-servis DB user'ları + secret adı (eski `clients/` paketinden; DB'ler smpcommon/smpidentity/… mevcut).
