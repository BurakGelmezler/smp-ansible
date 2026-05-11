# ⚠️ PROD MTA (Doruk DC) — Ansible Inventory

> **THIS CLUSTER IS LIVE PRODUCTION.** Bu inventory mevcut, çalışan bir cluster için
> tanımlandı — sıfırdan kurulum **DEĞİL**. VM seviyesinde ve cluster içinde
> Ansible'ın bilmediği elle yapılmış kritik konfigürasyonlar var. Bunları ezme.

## ⛔ DOKUNULMAYACAKLAR

### VM seviyesi (her worker'da `prd-x-kubw-01..05`)
- `/usr/local/bin/mta-ips.sh` + `/etc/systemd/system/mta-ips.service`
  → her worker'da dummy0 + policy route table 100 kuruyor (MTA outbound IP partition).
- `/etc/sysctl.d/99-disable-ipv6.conf` (IPv6 disable — MX bind fix, 2026-05).
- ens224 public NIC + dummy0 IP listesi worker başına farklı, host_vars yorumlarına bakın.

### K8s seviyesi
- `HelmChartConfig kube-system/rke2-cilium` — `k8sServiceHost: 10.111.73.70` + `hubble.metrics.dashboards.namespace: smp-observability` (2026-05-10 fix).
- `smp-mta` namespace tamamı: smpmta DaemonSet, TSA, Dragonfly + local PV `dragonfly-persistent` (nodeAffinity `prd-x-kubw-02`).
- ECK Elasticsearch/Kibana `smp-observability` namespace'inde.
- Smpmta-policy Lua ConfigMap.

## 🚫 ASLA ÇALIŞTIRILMAYACAK PLAYBOOK'LAR

Bu inventory ile aşağıdakiler **HİÇBİR ZAMAN** çalıştırılmaz — RKE2 reinstall'a,
network/firewall override'a, common role'ünün `/etc/resolv.conf` yazmasına,
sysctl ezilmesine yol açar:

```
playbooks/kubernetes.yml         # RKE2 install/reset — CLUSTER WIPE riski
playbooks/site.yml               # tüm data layer + common
playbooks/common.yml             # /etc/resolv.conf, sysctl, firewall, dnf
playbooks/preflight.yml          # genelde safe ama gereksiz
playbooks/certificates.yml       # /etc/pki override
```

## ✅ İZİN VERİLEN KULLANIM

- `ansible -i customers/prod-mta/k8s.yml all -m ping` — connectivity test
- `ansible -i customers/prod-mta/k8s.yml all -m shell -a 'uptime'` — ad-hoc query
- `customer-docs` role render (DELIVERY-REPORT, bookmarks)
- Gelecekte yazılacak read-only / surgical playbook'lar (örn. log toplama, etcd snapshot)

## 📦 docs/ dizini

```
docs/
├── PROD-MTA-VM-INVENTORY.md      # hand: VM listesi, network, per-VM cred, ESXi
├── PROD-MTA-ACCESS.md            # hand: K8s, MTA mgmt, Dragonfly, observability, helm
├── PROD-MTA-DELIVERY-REPORT.md   # hand (sonraki ansible run override eder)
├── open-bookmarks.ps1            # hand: Chrome bookmark sync
├── disaster-recovery/            # TÜM DR docs (infra + workload):
│   ├── README.md
│   ├── 01-vm-network.md          (infra) dummy0 + policy routing + mta-ips.sh
│   ├── 02-vm-os.md               (infra) sysctl, firewalld, DNS
│   ├── 03-k8s-cluster.md         (infra) RKE2 + Cilium HCC
│   ├── 04-mta-app.md             (workload) smp-mta helm release + PV
│   ├── 05-lua-policy.md          (workload) smpmta-policy Lua
│   ├── 06-dragonfly-schema.md    (workload) Dragonfly Redis schema
│   ├── 07-dns-ip-allocation.md   (workload) aka.sm DNS + 508 IP map
│   └── 08-observability.md       (workload) Grafana 3 dashboard + Prometheus + ECK
└── backups/2026-05-11/           # state snapshot
    ├── README.md
    ├── k8s/                       (HCC, CRDs, nodes, SC, PV, Cilium, smp-mta, helm)
    ├── vm-master/prd-x-kubm-01/
    └── vm-workers/prd-x-kubw-{01..05}/
```

> NOT: `smp-helm` repo'sunda **`customers/<env>/docs/` convention YOK** (DEV/PROD/UAT/ZRH'da yok). Tüm DR + backup + delivery docs `smp-ansible` tarafında.

Bir şey bozulursa ilk başvurulacak yer: `docs/disaster-recovery/README.md`.

## 🔐 Vault password

```
~/.config/ansible/prod-mta-vault-pass   # chmod 600, Bulutistan PROD'dan AYRI
```

Encrypt komutları için `host_vars/*.yml` ve `group_vars/all/vault.yml` header'larına bak.

## 🌐 Cluster özet

| Bilgi | Değer |
|-------|-------|
| API | `https://10.111.73.70:6443` (tek master, kube-vip yok) |
| Master | `prd-x-kubm-01` (10.111.73.70) |
| Worker | `prd-x-kubw-01..05` (10.111.73.71-75) |
| Public IPs (ens224) | 212.2.200.194-198 |
| Outbound IPs (dummy0) | 42 IP / 5 worker'a partition (host_vars'da detay) |
| Kubeconfig | `~/.kube/prod-mta-config` |
| Vault | Cluster içinde yok — Bulutistan Vault'a network erişimi de yok |
| ArgoCD | Yok (kuruluyorsa `smp-helm/customers/prod-mta/smp-delivery/` kullanılır; **automated sync KAPALI başlat**) |
