# PROD MTA — Disaster Recovery

> Bu dizin **PROD MTA cluster'ı sıfırdan yeniden kurmak gerekirse** her şeyin
> nasıl yapıldığını anlatır. VM seviyesinden Lua policy'ye, IP allocation'a
> kadar tüm kritik konfigürasyon burada.
>
> Backup ham dosyaları: `../backups/2026-05-11/`
> Bu doc: **insan-okunabilir açıklama + recreate adımları**.

## Cluster özeti

| Bilgi | Değer |
|-------|-------|
| Konum | Doruk DC, ESXi 82 |
| Topology | 3 master HA + 5 worker (RKE2 v1.35.4+rke2r1, kube-vip 10.111.73.10 ARP VIP) |
| Master | `prd-x-kubm-01` (10.111.73.70) |
| Workers | `prd-x-kubw-01..05` (10.111.73.71-75) |
| API | `https://10.111.73.70:6443` (tek master, kube-vip yok) |
| CNI | Cilium v1.19.1 (eBPF + KPR) |
| Pod / Service CIDR | 10.42.0.0/16 / 10.43.0.0/16 |
| Workload | smp-mta DaemonSet + TSA + Dragonfly + management console |
| Public outbound | 42 IP (212.2.200.200-220 + 212.2.203.200-220) |
| Public NIC (per worker) | ens224 (212.2.200.194-198) |

## Bu dizindeki dosyalar

| Dosya | İçerik | Recreate sırası |
|-------|--------|-----------------|
| [01-vm-network.md](01-vm-network.md) | ens192/ens224 + dummy0 + policy routing + `mta-ips.sh` doğru içerik + per-worker IP partition tablosu | 1 |
| [02-vm-os.md](02-vm-os.md) | Sysctl (IPv6 disable, RKE2, Cilium), firewalld mask, DNS, timezone, kernel modules | 2 |
| [03-k8s-cluster.md](03-k8s-cluster.md) | RKE2 server + agent config, Cilium HelmChartConfig (KPR + k8sServiceHost fix), node labels, kubeconfig | 3 |
| [04-mta-app.md](04-mta-app.md) | smp-mta namespace: smpmta DaemonSet, TSA, Dragonfly local PV (nodeAffinity), management console, helm values, DKIM keys | 4 |
| [05-lua-policy.md](05-lua-policy.md) | `smpmta-policy` ConfigMap — init.lua tam içerik (blocking, suppression, tenant routing, dynamic pools/sources), shaping.toml, tsa_init.lua | 4a |
| [06-dragonfly-schema.md](06-dragonfly-schema.md) | Dragonfly Redis key pattern'leri: sources, pools, blocked, suppression, isolated, shaping, tenant → pool | 5 |
| [07-dns-ip-allocation.md](07-dns-ip-allocation.md) | aka.sm DNS (A, MX, SPF, DKIM, DMARC) + PTR durumu + per-source IP map (42 source) | 6 |
| [08-observability.md](08-observability.md) | Prometheus + Grafana (3 SMP dashboard: MTA / Dragonfly / Nginx) + Elasticsearch/Kibana + Jaeger + OTel | 7 |

## Sıfırdan recreate akışı

```
1. VM provisioning (ESXi 82)
   - Rocky 9.7, 8 vCPU / 32GB / 200GB disk (worker), 4 vCPU / 16GB / 50GB (master)
   - ens192 (cluster, VLAN 73), ens224 (public, VLAN 376)
   - Hostname: prd-x-kubm-01, prd-x-kubw-01..05

2. VM OS prep
   → 02-vm-os.md uygula (sysctl, firewalld disable+mask, timezone, DNS, modules)

3. VM network setup
   → 01-vm-network.md uygula:
     - NetworkManager profile ens192 (cluster IP) ve ens224 (gateway IP)
     - /usr/local/bin/mta-ips.sh + /etc/systemd/system/mta-ips.service
     - systemctl enable --now mta-ips

4. K8s cluster
   → 03-k8s-cluster.md uygula:
     - RKE2 server kurulumu (master) — tls-san, disable-kube-proxy, cni:cilium
     - RKE2 agent (workers) — rejoin with token
     - Cilium HelmChartConfig override (kube-system/rke2-cilium)
     - Node label: role=mta (workers)
     - kubeconfig export

5. MTA workload deploy
   → 04-mta-app.md + 05-lua-policy.md uygula:
     - Namespace smp-mta + smp-observability
     - ECK Elasticsearch + Kibana (smp-observability)
     - Dragonfly local PV (manual, nodeAffinity: prd-x-kubw-02)
     - smp-mta helm install (values: smp-helm/customers/prod-mta/values/smp-mta.yaml)
     - smpmta-policy ConfigMap content doğrulama

6. Dragonfly seed
   → 06-dragonfly-schema.md uygula:
     - 42 source (src-200-200..220, src-203-200..220)
     - warmup pool (default)
     - tenant defaults

7. DNS + email auth
   → 07-dns-ip-allocation.md uygula:
     - aka.sm A records (mta1..508)
     - SPF, DKIM, DMARC
     - PTR (network team, kademeli)

8. Observability + dashboards
   → 08-observability.md uygula:
     - kube-prometheus-stack + Jaeger + OTel install
     - 3 Grafana dashboard (smp-mta, smp-dragonfly, nginx-apigateway) apply

9. Smoke test
   - Test gönderim (operator)
   - Bounce flow doğrulama
   - Grafana SmartMessage folder'da dashboard'lar görünüyor mu?
```

## Kritik dokunulmazlar (ezme!)

1. **Cilium HelmChartConfig** `kube-system/rke2-cilium`:
   - `k8sServiceHost: 10.111.73.70` (10.111.68.90 eski cluster IP'siydi, 2026-05 öncesi)
   - `hubble.metrics.dashboards.namespace: smp-observability` (default `observability` değil)

2. **Dragonfly local PV** `dragonfly-persistent`:
   - `nodeAffinity: prd-x-kubw-02`
   - hostPath: `/data/dragonfly-persistent`
   - StorageClass: `local-storage`
   - Bu PV silinirse 42 source + pool + tenant routing + DKIM kaybolur (Dragonfly state)

3. **smpmta-policy ConfigMap** (Lua):
   - Tüm routing, blocking, suppression, DKIM signing logic burada
   - Helm release sürümü güncellenirken değişebilir — chart'tan render edilir
   - PROD-spesifik bir customization eklendiyse mutlaka chart'a commit

4. **DKIM private keys** (`smpmta-dkim-keys` Secret):
   - aka.sm + müşteri domain'leri için
   - Kaybolursa email reputation sıfırlanır (yeniden yayınlanma süresi haftalar)

5. **mta-ips.service + mta-ips.sh** (VM seviyesi):
   - Worker reboot'ta dummy0 setup için
   - Her worker'ın IP partition'ı FARKLI (01-vm-network.md tabloya bak)
   - ⚠️ **Şu an script bozuk** — `$i` → `\` düzeltilmesi gerekiyor (01-vm-network.md "Bilinen problemler")

6. **IPv6 disable sysctl** (`/etc/sysctl.d/99-disable-ipv6.conf`):
   - 2026-05'te MX bind failure çözmek için eklendi
   - Açılırsa smtp client IPv6 MX'lere bağlanmaya çalışır, fail eder

7. **3 Grafana dashboard ConfigMap** (smp-observability ns):
   - `grafana-dashboard-smp-mta` / `grafana-dashboard-smp-dragonfly` / `grafana-dashboard-nginx-apigateway`
   - Canonical kaynak: `smp-helm/smp-observability/files/dashboards/*.json`
   - 2026-05-11'de chart kaynaktan manuel apply edildi (smp-observability chart kurulu değil)

## Backup

Bu cluster'ın state'inin ham yedeği (2026-05-11):

| Konu | Konum |
|------|-------|
| VM master config (RKE2 server + manifests + sysctl + network) | `../backups/2026-05-11/vm-master/prd-x-kubm-01/` |
| VM workers config (mta-ips + sysctl + nmcli + IPs) | `../backups/2026-05-11/vm-workers/prd-x-kubw-{01..05}/` |
| K8s cluster (HCC, CRDs, nodes, SC, PV, Cilium config) | `../backups/2026-05-11/k8s/00-06,40-*` |
| K8s workload (smp-mta tam dump, helm manifest, ECK CRs) | `../backups/2026-05-11/k8s/10-30-*` |
| Restore senaryoları | `../backups/2026-05-11/README.md` |
