# 03 — K8s Cluster (RKE2 + Cilium + HelmChartConfig)

> Live: RKE2 v1.35.2+rke2r1, Cilium v1.19.1 eBPF + KPR, 1 master + 5 worker.
> Master tek (HA değil) — 3 master'a çıkıldığında kube-vip aktive edilecek.

## RKE2 versions

| Kaynak | Version |
|--------|---------|
| RKE2 | v1.35.2+rke2r1 |
| K8s | v1.35.2 |
| Cilium | v1.19.1 |
| CoreDNS | (RKE2 bundled) |
| Ingress-Nginx | (RKE2 bundled) |
| Metrics Server | (RKE2 bundled) |

## RKE2 server config (master)

`/etc/rancher/rke2/config.yaml` on `prd-x-kubm-01`:

```yaml
write-kubeconfig-mode: "0644"
tls-san:
  - 10.111.68.90      # ESKİ master IP (cluster rebuild öncesi) — tls cert için
  - 10.111.73.70      # AKTİF master IP
  - prd-x-kubm-01
node-name: prd-x-kubm-01
cni: cilium
disable-kube-proxy: true       # Cilium KPR yapacak
```

> `disable-kube-proxy: true` + Cilium `kubeProxyReplacement: true` ile kube-proxy
> komple kaldırılır. Cilium eBPF dataplane içinde service routing yapar.

### Server kurulumu (sıfırdan)

```bash
# RKE2 binaries
curl -sfL https://get.rke2.io | INSTALL_RKE2_VERSION=v1.35.2+rke2r1 sh -

# Config
mkdir -p /etc/rancher/rke2
cat > /etc/rancher/rke2/config.yaml <<'EOF'
write-kubeconfig-mode: "0644"
tls-san:
  - 10.111.73.70
  - prd-x-kubm-01
node-name: prd-x-kubm-01
cni: cilium
disable-kube-proxy: true
EOF

# HelmChartConfig override'ını manifests dizinine koy (RKE2 helm controller okur)
# İçerik aşağıda — "Cilium HelmChartConfig" bölümüne bak.
# /var/lib/rancher/rke2/server/manifests/rke2-cilium-config.yaml

systemctl enable --now rke2-server
# İlk boot 3-5 dakika sürer
```

Kubeconfig:
```bash
# Cluster admin (master üzerinde):
cat /etc/rancher/rke2/rke2.yaml

# Operator Mac:
scp prd-x-kubm-01:/etc/rancher/rke2/rke2.yaml ~/.kube/prod-mta-config
sed -i 's/127.0.0.1/10.111.73.70/g' ~/.kube/prod-mta-config
chmod 600 ~/.kube/prod-mta-config
```

## RKE2 agent config (workers)

`/etc/rancher/rke2/config.yaml` on her worker:

```yaml
server: https://10.111.73.70:9345
token: K10921b5c7cbb2091bcb41501321ee74ede227690d9638e5ad5fee9f344f395d4a5::server:61e8098cb7b4f58a42b4e50c1b57a234
node-name: prd-x-kubw-01     # her worker'da kendi hostname'i
```

> ⚠️ Token cluster master'dan alınır: `cat /var/lib/rancher/rke2/server/node-token`

### Agent kurulumu (per worker)

```bash
curl -sfL https://get.rke2.io | INSTALL_RKE2_VERSION=v1.35.2+rke2r1 INSTALL_RKE2_TYPE=agent sh -

mkdir -p /etc/rancher/rke2
cat > /etc/rancher/rke2/config.yaml <<EOF
server: https://10.111.73.70:9345
token: K10921b5c7cbb2091bcb41501321ee74ede227690d9638e5ad5fee9f344f395d4a5::server:61e8098cb7b4f58a42b4e50c1b57a234
node-name: $(hostname)
EOF

systemctl enable --now rke2-agent
```

Doğrulama (master'dan):
```bash
kubectl get nodes
# 1 master + N worker görmen lazım, hepsi Ready
```

## Cilium HelmChartConfig (⚠️ KRİTİK)

RKE2 helm controller `kube-system/rke2-cilium` chart'ını install eder. Default
değerler `kube-system` namespace'inde dashboards arar, default k8sServiceHost'u
ilk master IP'sini kullanır. Bizim cluster'da bu **override** edilmiştir:

```yaml
apiVersion: helm.cattle.io/v1
kind: HelmChartConfig
metadata:
  name: rke2-cilium
  namespace: kube-system
spec:
  failurePolicy: reinstall
  valuesContent: |
    # ⚠️ KPR ve k8sServiceHost — KUBE-PROXY YOKKEN HAYAT MEMAT
    kubeProxyReplacement: true
    k8sServiceHost: 10.111.73.70     # Aktif master, kube-vip yok
    k8sServicePort: 6443

    hubble:
      enabled: true
      relay:
        enabled: true
      ui:
        enabled: true
        service:
          type: NodePort
          nodePort: 31235
      metrics:
        enabled:
          - dns:query;ignoreAAAA      # AAAA ignore — IPv6 disable strateji
          - drop
          - tcp
          - flow
          - icmp
          - http
        serviceMonitor:
          enabled: true
          labels:
            release: kube-prometheus  # Prometheus discovery için
        dashboards:
          enabled: true
          namespace: smp-observability  # default 'observability' DEĞİL!

    operator:
      replicas: 1                       # tek master, replica 1 yeterli
```

### Bu HCC neden bu kadar kritik

**1. `k8sServiceHost: 10.111.73.70`** — Cilium pod'larının K8s API'sine erişimi için
direkt IP. kube-proxy yok, dolayısıyla `kubernetes.default.svc` üstünden API'ye
erişim Cilium tarafından sağlanır. Bu IP yanlış ise Cilium **4900+ restart döngüsüne**
girer (2026-05-10'da yaşandı: eski cluster IP 10.111.68.90 buraya hardcoded'di,
cluster rebuild sonrası unutulmuştu).

**2. `kubeProxyReplacement: true`** — RKE2 config `disable-kube-proxy: true` ile
eşleşir. İkisi farklı olursa cluster service routing kırılır.

**3. `dashboards.namespace: smp-observability`** — Default `observability`. Bizim
cluster'da observability namespace adı `smp-observability` (smp- prefix convention).
Yanlış olursa `helm-install-rke2-cilium` job'u `namespaces "observability" not found`
ile CrashLoopBackOff'a girer (2026-05-10'da yaşandı, fix sonrası 1 dk içinde Completed).

### HCC dosya konumu

HCC iki yere konabilir:
1. **Cluster içi K8s kaynağı:** `kubectl apply -f <hcc.yaml>` ile namespace
   `kube-system`'e
2. **Master `manifests/` dizini:** `/var/lib/rancher/rke2/server/manifests/rke2-cilium-config.yaml`
   — RKE2 boot'ta otomatik apply eder

İkincisi daha güvenli (cluster reinstall'da otomatik gelir). Mevcut cluster'da bu
yöntem kullanılıyor:

```bash
# Master üzerinde:
cat /var/lib/rancher/rke2/server/manifests/rke2-cilium-config.yaml
# Yukarıdaki HCC YAML'ı görünmeli
```

Apply:
```bash
kubectl apply -f - <<'EOF'
apiVersion: helm.cattle.io/v1
kind: HelmChartConfig
metadata:
  name: rke2-cilium
  namespace: kube-system
spec:
  failurePolicy: reinstall
  valuesContent: |
    kubeProxyReplacement: true
    k8sServiceHost: 10.111.73.70
    k8sServicePort: 6443
    hubble:
      enabled: true
      relay: { enabled: true }
      ui: { enabled: true, service: { type: NodePort, nodePort: 31235 } }
      metrics:
        enabled: [dns:query;ignoreAAAA, drop, tcp, flow, icmp, http]
        serviceMonitor:
          enabled: true
          labels: { release: kube-prometheus }
        dashboards: { enabled: true, namespace: smp-observability }
    operator:
      replicas: 1
EOF
# ~30s içinde rke2-cilium HelmChart reconcile eder, Cilium DS reload olur
```

## Node labels (workers)

Workers `role=mta` label'a sahip — smp-mta DaemonSet `nodeSelector` ile bunu kullanır:

```bash
for n in prd-x-kubw-01 prd-x-kubw-02 prd-x-kubw-03 prd-x-kubw-04 prd-x-kubw-05; do
  kubectl label node $n role=mta --overwrite
  kubectl label node $n smartmessage.com/role=worker --overwrite
done
```

Master taint default'tan gelir (control-plane:NoSchedule), MTA pod'ları master'a inmez.

## Namespace'ler

| Namespace | İçerik |
|-----------|--------|
| `kube-system` | RKE2 core: Cilium, Hubble, CoreDNS, Ingress-Nginx, Metrics Server, HelmChartConfigs |
| `smp-mta` | smpmta DaemonSet, TSA, Dragonfly, management console (bak: [04-mta-app.md](04-mta-app.md)) |
| `smp-observability` | ECK Elasticsearch + Kibana + kube-prometheus (bak: [04-mta-app.md](04-mta-app.md)) |
| `default` | Şu an boş (önceden gitlab-runner / debug pod'ları vardı, temizlendi) |

ArgoCD **şu an YOK** — helm release ile direkt deploy. ArgoCD ileride kurulursa
adoption planı: `smp-helm/customers/prod-mta/README.md` (manuel sync only).

## Kubeconfig

| Konum | Yapı |
|-------|------|
| Master | `/etc/rancher/rke2/rke2.yaml` (server: https://127.0.0.1:6443) |
| Operator Mac | `~/.kube/prod-mta-config` (server: https://10.111.73.70:6443) |

## etcd snapshot policy

RKE2 server otomatik etcd snapshot alır:
- Konum: `/var/lib/rancher/rke2/server/db/snapshots/`
- Default: günde 1 kez, son 5 snapshot saklanır
- Restore: `rke2 server --cluster-reset-restore-path=<snapshot-path>`

Snapshot detayı backup README'de. Restore senaryosu için RKE2 docs'a bak:
https://docs.rke2.io/backup_restore

## Cluster hazır olduğunu doğrulama

```bash
# Nodes
kubectl get nodes -o wide
# 1 master + 5 worker, hepsi Ready

# Cilium
kubectl -n kube-system get pods -l k8s-app=cilium
# 6 pod (master+5 worker), hepsi Running, restart 0-1

# Cilium status
kubectl -n kube-system exec ds/cilium -- cilium status --brief
# OK lines

# Hubble
curl http://10.111.73.71:31235  # Hubble UI

# CoreDNS
kubectl -n kube-system get pods -l k8s-app=kube-dns
# 2 pod Running

# HelmChartConfig
kubectl -n kube-system get helmchartconfigs
# rke2-cilium görünmeli
```

## Bilinen problemler

1. **Tek master = SPOF.** Master crash olursa cluster yönetimi durur (workload
   çalışmaya devam eder ama yeni pod schedule olmaz). HA için 3 master + kube-vip
   gerekir — open task.
2. **k8sServiceHost: 10.111.73.70 hardcoded.** Master IP'si değişirse Cilium'u
   manuel update gerekir (2026-05-10 deneyimi).
