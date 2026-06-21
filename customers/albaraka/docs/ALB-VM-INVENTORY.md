# Albaraka Katılım Bankası — VM Inventory

**Oluşturulma:** 2026-06-20 (el ile — IP'ler müşteriden alındığında güncelle)
**Inventory:** `customers/albaraka/`
**Env:** `prod`
**OS:** Rocky Linux 9.x (müşteri managed)
**SMP Versiyonu:** v2.14.5 (offline/airgap bundle)

> Bu dosya `customer-docs` ansible role'ü tarafından generate edilir.
> Şu an IP'ler bilinmediği için placeholder içermektedir.
> IP'ler netleşince `data.yml` güncellendikten sonra:
> `ansible-playbook -i customers/albaraka/data.yml playbooks/docs.yml`
> komutu ile yeniden üretilebilir.

---

## 1. Hostname standard

```
ALB-Y-{ROLE}-NN
     |        |          |
     |        |          └─ instance index (01, 02, 03, …)
     |        └─ role code (MONG, RDIS, RBMQ, MSQL, ORCL, …)
     └─ DC code (Y = Albaraka DC)
```

---

## 2. Mimari Özeti

| Katman | Yönetim | Notlar |
|--------|---------|--------|
| **K8s cluster** | Müşteri (SKIP) | Ansible ile kurulmadı |
| **Data layer** | Müşteri (SKIP) | Ansible exporter-only |
| **API Gateway** | K8s HAProxy Helm | VM Nginx yok |
| **Offline registry** | Harbor (müşteri) | bundle → push |
| **Vault unseal** | Shamir (5/3) | AWS KMS yok |

---

## 3. Nodes by role

> **TODO:** Tüm `TODO_*` değerleri müşteriden alınan gerçek IP'lerle güncellenmeli.

### 3.1 Kubernetes Cluster (müşteri managed)

| Hostname | IP | Notlar |
|----------|----|--------|
| `alb-y-kubm-01` | TODO | master |
| `alb-y-kubm-02` | TODO | master |
| `alb-y-kubm-03` | TODO | master |
| `alb-y-kubw-01` | TODO | worker |
| `alb-y-kubw-02` | TODO | worker |
| `alb-y-kubw-03` | TODO | worker |

### 3.2 MongoDB ReplicaSet (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | Role |
|----------|----|------|-----|------|------|
| `alb-y-mong-01` | 10.155.7.211 | ? | ? | ? | primary |
| `alb-y-mong-02` | 10.155.7.212 | ? | ? | ? | secondary |
| `alb-y-mong-03` | 10.155.7.213 | ? | ? | ? | secondary |

### 3.3 Redis Sentinel (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | Role |
|----------|----|------|-----|------|------|
| `alb-y-rdis-01` | 10.107.33.31 | ? | ? | ? | master + sentinel |
| `alb-y-rdis-02` | 10.107.33.32 | ? | ? | ? | slave + sentinel |
| `alb-y-rdis-03` | 10.107.33.33 | ? | ? | ? | slave + sentinel |

### 3.4 RabbitMQ Cluster (3 nodes)

| Hostname | IP | vCPU | RAM | Disk | Role |
|----------|----|------|-----|------|------|
| `alb-y-rbmq-01` | TODO_RMQ_IP_1 | ? | ? | ? | disc |
| `alb-y-rbmq-02` | TODO_RMQ_IP_2 | ? | ? | ? | disc |
| `alb-y-rbmq-03` | TODO_RMQ_IP_3 | ? | ? | ? | disc |

### 3.5 MSSQL (harici müşteri sunucusu)

| Hostname | FQDN | Port | Servis |
|----------|----|------|--------|
| `dbosmartmessage01` | rota_prod.albarakaturk.local | 1433 | MSSQL 2025 |

---

## 4. K8s Cluster Bilgileri (müşteriden alınacak)

| Key | Value |
|-----|-------|
| K8s distribution | ? (müşteri managed) |
| Control-plane VIP | TODO_K8S_VIP |
| StorageClass | ? (`kubectl get storageclass`) |
| CNI | ? |

---

## 5. Host Exporters (Prometheus scrape targets)

| Host group | Exporter | Port | Ansible role |
|---|---|---|---|
| Tüm VM'ler | node_exporter | 9100 | `node-exporter` |
| MongoDB | mongodb_exporter | 9216 | `mongodb-exporter` |
| Redis | redis_exporter | 9121 | `redis-exporter` |
| RabbitMQ | rabbitmq_prometheus plugin | 15692 | `rabbitmq-exporter` |
| MSSQL | mssql_exporter | 4000 | `mssql-exporter` |

---

## 6. Disk Mount Noktaları (müşteriden doğrulanacak)

> Zurich'te /data/* → root disk (37G) doldu, /mnt/data'ya migrate edildi.
> Albaraka'da baştan doğru ayarlayın:

```bash
# Her data VM'de:
df -h
lsblk
```

Beklenen: büyük veri diski `/mnt/data`'ya mount edilmiş.
`data.yml`'deki `*_data_dir` override'ları buna göre set edilmeli.
