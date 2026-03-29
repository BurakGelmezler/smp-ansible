# Data Layer Ansible Test Report
**Date:** 2026-03-29
**Tester:** Automated via Claude (on behalf of Oguz)
**Environment:** ANSTST-02/03/04 (Rocky Linux 9.5/9.7)
**Branch:** main (commit 8c06b18)

---

## Test Matrix (5 Services x 4 Scenarios)

| Servis | SSL-Free Basic | SSL-Free Advanced | SSL Basic | SSL Advanced |
|--------|:-:|:-:|:-:|:-:|
| RabbitMQ | PASS | PASS | PASS | PASS |
| Redis | PASS | PASS | PASS | PASS |
| MongoDB | PASS | PASS | PASS | PASS |
| Dragonfly | PASS | PASS | PASS | PASS |
| SeaweedFS | PASS | PASS | PASS | PASS |

**Result: 20/20 PASS, 0 FAIL**

---

## Timing Summary

| Test Scenario | Nodes | Duration | failed | unreachable |
|---------------|-------|----------|--------|-------------|
| SSL-Free Basic | anstst-02 | ~8:00 | 0 | 0 |
| SSL-Free Advanced | anstst-02/03/04 | ~10:00 (optimized) | 0 | 0 |
| SSL Basic (TLS+fallback) | anstst-02 | **22:31** | 0 | 0 |
| SSL Advanced (TLS+fallback) | anstst-02/03/04 | **25:28** | 0 | 0 |

### SSL Advanced PLAY RECAP
```
anstst-02: ok=207  changed=51  unreachable=0  failed=0  skipped=41
anstst-03: ok=153  changed=34  unreachable=0  failed=0  skipped=58
anstst-04: ok=153  changed=34  unreachable=0  failed=0  skipped=58
```

### SSL Top 20 Slowest Tasks
```
certificates : Copy service certificates (.crt, .key, .pem) --- 106.30s
certificates : Copy service certificates (.crt, .key, .pem) ---- 95.94s
certificates : Copy service certificates (.crt, .key, .pem) ---- 93.18s
certificates : Copy service certificates (.crt, .key, .pem) ---- 85.42s
certificates : Copy service PFX files -------------------------- 33.36s
certificates : Copy service PFX files -------------------------- 32.85s
certificates : Copy service PFX files -------------------------- 28.12s
certificates : Copy service PFX files -------------------------- 26.25s
mongodb : restart-mongod --------------------------------------- 23.26s
common : Apply sysctl tuning ----------------------------------- 23.14s
certificates : Copy SeaweedFS compat certs --------------------- 21.70s
mongodb : Stop and disable default mongod service -------------- 20.90s
mongodb : Apply MongoDB sysctl tuning -------------------------- 19.22s
redis : Apply Redis sysctl tuning ------------------------------ 19.11s
certificates : Copy SeaweedFS compat certs --------------------- 18.62s
certificates : Copy SeaweedFS compat certs --------------------- 17.74s
seaweedfs : restart-seaweedfs-volume --------------------------- 16.76s
certificates : Copy SeaweedFS compat certs --------------------- 15.59s
seaweedfs : Create SeaweedFS directories ----------------------- 15.42s
rabbitmq : restart-rabbitmq ------------------------------------ 12.97s
```

> Note: Cert copy times inflated by VPN latency (~20ms RTT). On local network expect 5-10x faster.

---

## TLS Configuration

```yaml
tls_enabled: true
tls_nossl_fallback: true   # Both TLS and plain ports active
```

- Certificates sourced from `sm.ansible/certs/` (SmartMessage Internal CA, RSA 4096, 25yr)
- Cert naming: `{service}.sandbox.smp.{crt|key|pem|pfx}`
- Remote path: `/etc/smartmessage/certs/`
- PFX password per environment (sandbox/prod)

### Per-Service TLS Status

| Service | TLS Port | Plain Port | Cert Files |
|---------|----------|------------|------------|
| RabbitMQ | 5671 (amqp/ssl) | 5672 (amqp) | rabbit.sandbox.smp.* |
| Redis | 6379 (tls) | 6379 (fallback) | redis.sandbox.smp.* |
| MongoDB | 27017 (preferSSL) | 27017 (allowSSL) | mongo.sandbox.smp.* |
| Dragonfly | 6400 (tls) | 6400 (fallback) | dragonfly.sandbox.smp.* |
| SeaweedFS | N/A (nossl_fallback) | 9333/8080/8888/8333 | seaweedfs.sandbox.smp.* |

---

## Service Details

### RabbitMQ 3.13.7 (Erlang 26.2.5.4)

| Item | Basic | Advanced |
|------|-------|----------|
| Mode | Standalone | 3-node cluster (autoheal) |
| Cluster name | N/A | test-rmq |
| Plugins | 11 active | 11 active |
| Management UI | :15672 | :15672 (all nodes) |
| Prometheus | :15692 | :15692 (all nodes) |
| TLS listener | :5671 | :5671 (all nodes) |

**Plugins:** rabbitmq_management, rabbitmq_prometheus, rabbitmq_shovel, rabbitmq_shovel_management, rabbitmq_delayed_message_exchange, rabbitmq_consistent_hash_exchange, rabbitmq_stream, rabbitmq_mqtt, rabbitmq_federation, rabbitmq_federation_management, rabbitmq_tracing

**Tuning:** max_message_size=200MB, consumer_timeout=30min, vm_memory_high_watermark=0.7, disk_free_limit=10GB, collect_statistics=fine(5s), cluster_partition_handling=autoheal, LimitNOFILE=100000

### Redis 8.0.6 (source build)

| Item | Basic | Advanced |
|------|-------|----------|
| Mode | Standalone | Master + 2 Slaves + 3 Sentinels |
| Port | 6379 | 6379 (+ Sentinel 26379) |
| Auth | Password | Password |
| Sentinel quorum | N/A | 2 |
| TLS | Enabled (with fallback) | Enabled (with fallback) |

**Tuning:** THP disabled (runtime+boot), overcommit_memory=1, somaxconn=511, tcp_keepalive 60s/10s/4, tcp_max_syn_backlog=4096, lazyfree=yes, maxmemory-policy=allkeys-lru, LimitNOFILE=100000

### MongoDB 8.0

| Item | Basic | Advanced |
|------|-------|----------|
| Mode | Standalone (auth) | 3-node ReplicaSet (test-rs) |
| Port | 27017 | 27017 |
| Auth | keyFile + admin | keyFile + admin |
| TLS | preferSSL | preferSSL |
| Primary election | N/A | Priority-based (10/5/5) |
| Oplog | 2048 MB | 2048 MB |

**Tuning:** THP disabled, swappiness=1, zone_reclaim_mode=0, max_map_count=262144, fs.file-max=98000, tcp_keepalive 120s/10s/9, WiredTiger cache=1GB, LimitNOFILE=64000, LimitNPROC=64000

### Dragonfly (Redis-compatible)

| Item | Basic | Advanced |
|------|-------|----------|
| Mode | Single node | Single node |
| Port | 6400 | 6400 |
| Auth | Password | Password |
| TLS | Enabled (with fallback) | Enabled (with fallback) |

### SeaweedFS (Distributed Object Storage)

| Item | Basic | Advanced |
|------|-------|----------|
| Components | master+volume+filer+s3 | master+volume+filer+s3 (distributed) |
| Replication | 000 (none) | 001 (1 extra copy) |
| Master | anstst-02 :9333 | anstst-02 :9333 |
| Volume | anstst-02 :8080 | anstst-02/03/04 :8080 |
| Filer | anstst-02 :8888 | anstst-02 :8888 |
| S3 Gateway | anstst-02 :8333 | anstst-02 :8333 |
| Metrics | :9321/:9322/:9323/:9324 | :9321/:9322/:9323/:9324 |

---

## Fixes Applied During Testing

| # | Issue | Root Cause | Fix |
|---|-------|-----------|-----|
| 1 | RabbitMQ Mnesia `{killed, {mnesia_app, start}}` | Cleanup targeted wrong dirs | Fixed cleanup path in cluster.yml |
| 2 | `delayed_message_exchange` plugin not found | Community plugin needs .ez download | Added get_url task in install.yml |
| 3 | Plugin download to wrong directory | Hardcoded path doesn't exist | Dynamic path detection via `find` |
| 4 | Redis Sentinel crash | `groups['redis_master']` doesn't exist | Replaced with `redis_role` host var lookup |
| 5 | Certs role running when TLS off | Unconditional meta dependency | Added `when: tls_enabled` condition |
| 6 | Common role running 4x | `role: common` in all meta deps | Removed from meta, Phase 1 handles it |

---

## Old Repo Patterns Applied

From 3 GitLab repos (IDs: 80674907, 74697948, 74697856):

1. **Sysctl kernel tuning** - TCP keepalive, backlog, port range, tw_reuse (all services)
2. **Transparent Hugepages disable** - Runtime + systemd boot service (Redis, MongoDB)
3. **Systemd LimitNOFILE overrides** - Per-service drop-in configs (all services)
4. **Logrotate** - Weekly rotation with compression (Redis, MongoDB)
5. **RabbitMQ cluster** - stop_app/reset/join_cluster/start_app flow
6. **Redis Sentinel** - Master detection from host vars, separate systemd unit
7. **MongoDB ReplicaSet** - Priority-based members, keyfile auth, localhost exception

---

## Performance Optimizations

| Optimization | Impact |
|-------------|--------|
| Remove `role: common` from 7 meta dependencies | ~4.5 min saved (was running 4x) |
| Skip certificates when `tls_enabled=false` | ~4 min saved in SSL-free mode |
| SSH ControlPersist=60s | Connection reuse across tasks |

### SSL vs SSL-Free Overhead
- **Basic:** +14:31 (22:31 vs ~8:00) — cert copy dominates
- **Advanced:** +15:28 (25:28 vs ~10:00) — 3 nodes x cert files

---

## Test Inventories

**Basic:** `inventory/test-basic-02/hosts.yml` - Single node on anstst-02 (10.111.46.141)
**Advanced:** `inventory/test-advanced/hosts.yml` - 3-node on anstst-02/03/04 (10.111.46.141-143)

---

## Next Steps

- [ ] SSL-only mode test (tls_nossl_fallback: false) - strict TLS without plain ports
- [ ] Vault integration for certificate management
- [ ] PostgreSQL Patroni HA testing
- [ ] Prometheus exporters validation
- [ ] Production inventory preparation
- [ ] Certificate rotation automation
