# NFS Role

K8s PVC storage için NFS server. İki mod: **basic** (tek node, dev) ve **advanced** (2-node HA, uat/prod).

## Modlar

### Basic (dev)
- Tek VM, `nfs-utils` + `nfs4-acl-tools`
- `/data/nfs/k8s-pvc` export, K8s provisioner bunu mount eder
- Tek nokta arıza (SPOF) — dev için kabul edilir

### Advanced (uat/prod) — 2-node HA
- 2 NFS VM, aynı subnet
- **DRBD** synchronous block replication (`/dev/sdb` → `/dev/drbd0`)
- **Pacemaker + Corosync** cluster manager
- **Managed VIP** (IPaddr2 resource, Pacemaker ile taşınır) — K8s StorageClass bu IP'ye bakar
- Failover: primary ölürse Pacemaker 30-60s içinde DRBD master'ı passive node'a promote eder, mount + NFS servisi + VIP oraya taşınır

```
  nfs-01 (active)          nfs-02 (passive)
  ┌──────────────┐          ┌──────────────┐
  │ nfs-server   │◄──DRBD──►│ nfs-server   │
  │ /data/nfs    │  sync    │ /data/nfs    │
  │ (mounted)    │  repl    │ (not mnt)    │
  └──────┬───────┘          └──────────────┘
         │
    VIP <nfs_ha_vip>  ← K8s StorageClass (nfs-subdir-external-provisioner)
    (Pacemaker managed)
```

## Pre-requisites (advanced mode)

Her iki NFS VM'de:
- Rocky/RHEL 9.x
- İki disk: OS (1) + DRBD backing (2, aynı boyutta min 50 GB)
- `/dev/sdb` (varsayılan) veya `nfs_ha_drbd_backing_disk` ile override edilir
- Aynı subnet, birbirine 7788/tcp (DRBD), 2224/tcp (pcsd), 5404-5405/udp (corosync) erişimi
- `nfs` inventory grubunda **tam 2 host**

## Inventory örneği

```yaml
# inventory/<env>/data.yml (advanced)
all:
  vars:
    deployment_mode: advanced

  children:
    nfs:
      hosts:
        <env>-<dc>-nfss-01:
          ansible_host: 10.x.x.90
        <env>-<dc>-nfss-02:
          ansible_host: 10.x.x.91
      vars:
        nfs_ha_vip: "10.x.x.89"
        nfs_ha_vip_nic: "ens192"
        nfs_ha_drbd_backing_disk: "/dev/sdb"
        nfs_ha_hacluster_password: "{{ vault_nfs_hacluster_password }}"
```

`group_vars/all/vault.yml` (ansible-vault ile encrypted):
```yaml
vault_nfs_hacluster_password: "<strong-password>"
```

## Kurulum

```bash
# Advanced mode (2 node):
ansible-playbook -i inventory/<env>/data.yml playbooks/storage.yml --limit nfs

# İlk kurulum primary'de filesystem yaratır + Pacemaker cluster initialize eder.
# İkinci çalıştırma idempotent — resource'lar zaten varsa skip.
```

## Doğrulama

```bash
# Primary node'da:
pcs status
drbdadm status r0

# Beklenen:
#   Node List: nfs-01 (online), nfs-02 (online)
#   Resource Group:
#     * drbd-r0-clone (Master: nfs-01, Slave: nfs-02)
#     * drbd-fs        (Started: nfs-01)
#     * nfs-daemon     (Started: nfs-01)
#     * nfs-vip        (Started: nfs-01)
#   Daemon Status:  corosync/pacemaker: active/enabled
#
# DRBD: r0 role:Primary disk:UpToDate peer-disk:UpToDate
```

## Failover test

```bash
# Primary'i standby moda al → tüm resource'lar secondary'e geçer
ssh root@nfs-01
pcs node standby

# nfs-02'de kontrol
ssh root@nfs-02
pcs status                       # resource'lar burada olmalı
ip addr show ens192 | grep <VIP> # VIP burada olmalı
df -h /data/nfs                  # mount edilmiş olmalı

# K8s tarafı — pod'ların mount'u kendiliğinden yeniden yapar (30-60s)
kubectl get pv,pvc -A

# Geri al
ssh root@nfs-01
pcs node unstandby
```

## Split-brain kurtarma

DRBD primary split-brain tespit edilirse (her iki node primary iddiasında):
```bash
# "Kaybedecek" tarafta (data bilerek atılacak):
drbdadm secondary r0
drbdadm disconnect r0
drbdadm -- --discard-my-data connect r0

# Diğer tarafta:
drbdadm connect r0
```
Karar hangi tarafın data'sının kaybedileceği — **manuel review gerek**.

## Güvenlik notu — STONITH

Production'da **STONITH/fencing aktif olmalı** (iLO, iDRAC, IPMI veya SBD). Mevcut role default'u `nfs_ha_stonith_enabled: false` — bu basic setup. Fencing yoksa "double primary" (iki node'un kendini master sanması) riski var.

Production aktivasyonu için ayrı iş paketi: SBD disk kurulumu + `pcs stonith create ...`.

## Operasyonel ipuçları

- **DRBD sync rate:** `nfs_ha_drbd_sync_rate` default `100M` (100 MB/s). Ağ kapasitesine göre ayarla.
- **Disk büyütme:** `/dev/sdb`'yi büyüt → `drbdadm resize r0` → `resize2fs /dev/drbd0` (online).
- **DRBD paket kaynağı:** ELRepo DKMS (`kmod-drbd9x`), Rocky 9 için sertifikalı.
- **Monitoring:** Prometheus `drbd_exporter` + `pacemaker_exporter` önerilir (ayrı iş).
