# PROD MTA (Doruk DC) — State Backup 2026-05-11

> Cluster: 10.111.73.0/24 — 1 master + 5 worker, RKE2 v1.35.2, Cilium v1.19.1.
> Backup tarihi: 2026-05-11
> Amaç: ArgoCD bootstrap / Ansible playbook tetikleme **kazasıyla canlı state ezilirse**
> bu yedek baz alınarak geri yükleme yapılabilir.

## 🚨 KRİTİK BULGU — mta-ips.sh tüm worker'larda bozuk

Backup sırasında tespit edildi: **5 worker'da da** `/usr/local/bin/mta-ips.sh`
dosyasında `$i` değişkeni yerine literal `\` karakter var:

```bash
for i in 162 163 164 165 166 167 168 169 170 171; do
  ip addr add 212.2.200.\/32 dev dummy0 2>/dev/null     # ← $i yok, sadece \
  ip rule add from 212.2.200.\ table 100 2>/dev/null    # ← $i yok, sadece \
done
```

`2>/dev/null` ile silenced olduğu için fail sessizce geçiyor. Şu anki state:
- IP'ler **dummy0'da değil**, `ens224` üzerinde `noprefixroute` flag'li olarak
  configured (muhtemelen NetworkManager veya manuel `ip addr add` ile).
- `ip rule show` çıktısında ilgili `from 212.2.X.Y lookup 100` kuralları **var** —
  yani kurallar bir şekilde set edilmiş (muhtemelen önceki çalışan script
  versiyonu).

**Risk:** Worker reboot olduğunda `mta-ips.service` çalışır, script bozuk olduğu
için dummy0 hiçbir IP almaz; `ens224`'teki IP'ler NetworkManager profile'ında
kalıcı ise sorun olmaz, kalıcı değilse MTA outbound kırılır.

**Yapılması gereken (Oğuz onayı ile):**
1. Hangi mekanizma IP'leri ens224'e koyuyor anla: `nmcli con show` çıktıları
   bu backup'ta `vm-workers/*/full-state.txt` içinde.
2. `mta-ips.sh` doğru sürümünü tek tek 5 worker'a yaz (önce ev'e backup'la,
   sonra `for i in ...; do ip addr add 212.2.200.$i/32 ...`).
3. Bir worker'da test reboot yap, dummy0 ve rules doğru kuruldu mu doğrula.

---

## İçerik

### `k8s/` — Kubernetes API'sinden alınan tam dump'lar

| Dosya | İçerik |
|-------|--------|
| `00-cluster-info.txt` | `kubectl version`, `get nodes -o wide`, namespace listesi |
| `01-helmchartconfigs.yaml` | **THE FIX** — rke2-cilium HCC (k8sServiceHost: 10.111.73.70 + dashboards.namespace: smp-observability). Bu ezilirse Cilium yine 4900 restart-loop'a girer. |
| `02-helmcharts.yaml` | RKE2 addon CRs (cilium/coredns/ingress-nginx/metrics-server/snapshot-controller) |
| `03-nodes.yaml` | Node label/taint/annotation (worker `role=mta` label vb.) |
| `04-crds.yaml` + `04-crds-list.txt` | Cluster'da yüklü tüm CRD'ler |
| `05-storageclasses.yaml` | `local-storage` (Dragonfly hostPath için) |
| `06-pvs.yaml` | PV listesi (özellikle `dragonfly-persistent` — nodeAffinity prd-x-kubw-02) |
| `10-smp-mta-all.yaml` | smp-mta ns'deki tüm Deployment/DaemonSet/Service/Pod |
| `11-smp-mta-extras.yaml` | ConfigMap (Lua policy!), Secret, PVC, NetworkPolicy, ServiceMonitor, PodMonitor |
| `12-smp-mta-helm-list.txt` | helm release listesi |
| `12-helm-smp-mta-{values,manifest}.yaml` | helm release'in canlı values + tüm rendered manifest |
| `20-eck-cr.yaml` | smp-observability ECK Elasticsearch + Kibana CR |
| `20-smp-obs-summary.txt` | smp-observability ns özet |
| `30-argocd-ns.yaml` + `30-argocd-applications.yaml` | ArgoCD ŞU AN YOK (boş çıktı doğrulaması) |
| `40-cilium-config.yaml` + `40-cilium-ds.yaml` | Cilium ConfigMap + DaemonSet canlı state |

### `vm-master/prd-x-kubm-01/` — Master VM'den çekilen dosyalar

| Dosya | İçerik |
|-------|--------|
| `etc-rancher-rke2-config.yaml` | RKE2 server config (tls-san, cni, disable-kube-proxy) |
| `etc-rancher-rke2-listing.txt` | `/etc/rancher/rke2/` dizin içeriği |
| `etc-rancher-rke2-configd.yaml` | config.yaml.d/ override'ları (boş — yok) |
| `rke2-manifests-listing.txt` | `/var/lib/rancher/rke2/server/manifests/` listing |
| `rke2-manifests-content.yaml` | Manifests dizinindeki tüm YAML'lar (rke2-cilium config dahil!) |
| `node-token.txt` | Worker join token |
| `host-info.txt` | hostname, uname, OS release, uptime |
| `network-state.txt` | ip addr / route / rule |
| `sysctl-files.txt` | /etc/sysctl.conf + /etc/sysctl.d/* + effective ipv6/bridge/forwarding |
| `etcd-snapshots.txt` | etcd snapshot listesi (geri dönüş için kritik) |
| `systemctl-rke2-server.txt` | rke2-server unit status |

### `vm-workers/prd-x-kubw-{01..05}/` — Worker VM'lerden tek dosya per node

`full-state.txt` her worker'da şunları içerir:
- hostname / kernel / OS release
- `/usr/local/bin/mta-ips.sh` (⚠️ bozuk — yukarıdaki bulguya bak)
- `/etc/systemd/system/mta-ips.service`
- `systemctl status mta-ips`
- `/etc/sysctl.d/` listing + tüm conf dosyaları
- `/etc/rancher/rke2/config.yaml` (agent config)
- `ip addr show`, `ip route show`, `ip rule show`, `ip route show table 100`
- `ip link show dummy0`
- `nmcli con show` + `/etc/NetworkManager/system-connections/` listing
- `sysctl -a` effective (ipv6/forwarding/bridge filtreli)
- `systemctl status rke2-agent`
- firewalld enabled/active status

## Restore senaryoları

### 1. ArgoCD smp-mta DaemonSet'i ezdi
```bash
export KUBECONFIG=~/.kube/prod-mta-config
# DaemonSet'i geri yükle (helm manifest snapshot'tan)
kubectl apply -f docs/infrastructure/mta/backups/2026-05-11-prod-mta/k8s/12-helm-smp-mta-manifest.yaml
# Veya helm rollback (eğer release history var ise)
helm -n smp-mta history smp-mta
helm -n smp-mta rollback smp-mta <REV>
```

### 2. HelmChartConfig rke2-cilium ezildi (Cilium yine 4900 restart)
```bash
kubectl apply -f docs/infrastructure/mta/backups/2026-05-11-prod-mta/k8s/01-helmchartconfigs.yaml
# RKE2 helm controller ~30s içinde Cilium DS'yi yeniden render eder
```

### 3. Lua policy ConfigMap (smpmta-policy) ezildi
```bash
# 11-smp-mta-extras.yaml içinden ilgili ConfigMap'i extract et
yq 'select(.kind == "ConfigMap" and .metadata.name == "smpmta-policy")' \
  docs/infrastructure/mta/backups/2026-05-11-prod-mta/k8s/11-smp-mta-extras.yaml \
  | kubectl apply -f -
# smpmta pod'larında reload tetikle (HUP veya kumod kontrol komutu)
```

### 4. Dragonfly PV bozuldu (nodeAffinity prd-x-kubw-02)
- PV recreate: `06-pvs.yaml` içinden dragonfly-persistent PV'sini geri al
- Host path: `/data/dragonfly-persistent` on prd-x-kubw-02 (data zaten orada)
- Yeni PVC bind olduğunda Dragonfly snapshot'tan recover eder

### 5. Worker VM tamamen kaybolduysa
- `vm-workers/prd-x-kubw-XX/full-state.txt`'ten config'leri yeni VM'e taşı
- `mta-ips.sh` ve `.service` reinstall (⚠️ önce bozuk versiyon yerine doğrusunu yaz)
- RKE2 agent rejoin (token: `vm-master/prd-x-kubm-01/node-token.txt`)
