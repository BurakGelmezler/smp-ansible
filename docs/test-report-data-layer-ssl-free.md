# Data Layer Ansible Test Report - SSL-Free Deployment
**Date:** 2026-03-29
**Tester:** Automated via Claude (on behalf of Oguz)
**Environment:** ANSTST-02/03/04 (Rocky Linux 9.5/9.7)
**Branch:** main (commit fcd1b6b)
**TLS:** Disabled (tls_enabled: false)

---

## Test Summary

| Mode | Nodes | Services | Duration | Result |
|------|-------|----------|----------|--------|
| **Basic** (single node) | anstst-02 | RabbitMQ + Redis + MongoDB | **12:16** | **PASS** (failed=0) |
| **Advanced** (cluster/HA) | anstst-02/03/04 | RabbitMQ cluster + Redis Sentinel + MongoDB ReplicaSet | **14:03** | **PASS** (failed=0) |
| **Advanced v2** (optimized) | anstst-02/04 (03 SSH down) | Same (2 node) | **8:48** | **PASS** (failed=0, 03=unreachable) |

> **Perf fix:** Removed redundant `common` role from meta dependencies. Common ran 4x (once per service play) wasting ~4.5min on sysctl loops. After fix: common runs 1x in Phase 1 only. **Estimated 3-node time: ~10:00** (vs 14:03 before).

---

## Service Details

### RabbitMQ

| Item | Basic | Advanced |
|------|-------|----------|
| Version | 3.13.7 | 3.13.7 |
| Erlang | OTP 26 | OTP 26 |
| Mode | Standalone | 3-node cluster (autoheal) |
| Plugins | 11 active | 11 active |
| Management UI | :15672 | :15672 |
| Admin user | Created | Created |
| Vhost (smp) | Created | Created |

**Plugins enabled:** rabbitmq_management, rabbitmq_prometheus, rabbitmq_shovel, rabbitmq_shovel_management, rabbitmq_delayed_message_exchange (community), rabbitmq_consistent_hash_exchange, rabbitmq_stream, rabbitmq_mqtt, rabbitmq_federation, rabbitmq_federation_management, rabbitmq_tracing

**Production tuning applied:**
- `max_message_size`: 200 MB
- `consumer_timeout`: 30 min
- `vm_memory_high_watermark`: 0.7
- `disk_free_limit`: 10 GB
- `collect_statistics`: fine (5s interval)
- `cluster_partition_handling`: autoheal
- Sysctl: tcp_keepalive (60s/10s/4 probes), tcp_tw_reuse, somaxconn=65535, file-max=100000
- Systemd LimitNOFILE: 100000

### Redis

| Item | Basic | Advanced |
|------|-------|----------|
| Version | 8.0.6 (source build) | 8.0.6 (source build) |
| Mode | Standalone | Master + 2 Slaves + 3 Sentinels |
| Port | 6379 | 6379 (+ Sentinel 26379) |
| Auth | Password protected | Password protected |
| Sentinel quorum | N/A | 2 |

**Production tuning applied:**
- Transparent Hugepages disabled (runtime + systemd boot service)
- Sysctl: tcp_keepalive (60s/10s/4 probes), tcp_max_syn_backlog=4096, tcp_tw_reuse, tcp_fin_timeout=15
- vm.overcommit_memory=1, net.core.somaxconn=511
- Logrotate: weekly, 12 rotations, compressed
- Systemd LimitNOFILE: 100000
- Lazyfree enabled (eviction, expire, server-del, user-del)
- maxmemory-policy: allkeys-lru

### MongoDB

| Item | Basic | Advanced |
|------|-------|----------|
| Version | 8.0 | 8.0 |
| Mode | Standalone (auth enabled) | 3-node ReplicaSet (test-rs) |
| Port | 27017 | 27017 |
| Auth | keyFile + admin user | keyFile + admin user |
| Primary election | N/A | Automatic (priority-based) |
| Oplog size | 2048 MB | 2048 MB |

**Production tuning applied:**
- Transparent Hugepages disabled (runtime + systemd boot service)
- Sysctl: vm.swappiness=1, vm.zone_reclaim_mode=0, vm.max_map_count=262144, fs.file-max=98000
- TCP keepalive: 120s/10s/9 probes
- Systemd LimitNOFILE: 64000, LimitNPROC: 64000
- Logrotate: weekly, 12 rotations, compressed
- WiredTiger cache: 1 GB (configurable)

---

## Fixes Applied During Testing

| # | Issue | Root Cause | Fix |
|---|-------|-----------|-----|
| 1 | RabbitMQ Mnesia `{killed, {mnesia_app, start}}` on cluster join | Cleanup targeted wrong dirs, actual data in `rabbit@HOSTNAME/` | Fixed cleanup path in cluster.yml |
| 2 | `rabbitmq_delayed_message_exchange` plugin not found | Community plugin requires .ez download | Added get_url task in install.yml |
| 3 | Plugin download to wrong directory | Hardcoded `/usr/lib/rabbitmq/plugins` doesn't exist | Dynamic path detection via `find` |
| 4 | Redis Sentinel crash `No such file or directory` | `groups['redis_master']` doesn't exist in inventory | Replaced with `redis_role` host var lookup |
| 5 | Certificates role running when TLS disabled | Unconditional `role: certificates` in meta dependencies | Added `when: tls_enabled` condition |
| 6 | Common role running 4x (once per service play) | `role: common` in all meta dependencies + Phase 1 | Removed from meta, Phase 1 handles it (~4.5min saved) |

---

## Old Repo Patterns Applied

Reviewed 3 GitLab repos (IDs: 80674907, 74697948, 74697856) and applied proven patterns:

1. **Sysctl kernel tuning** - TCP keepalive, backlog, port range, tw_reuse (all 3 services)
2. **Transparent Hugepages disable** - Runtime + systemd boot service (Redis, MongoDB)
3. **Systemd LimitNOFILE overrides** - Per-service drop-in configs (all 3 services)
4. **Logrotate** - Weekly rotation with compression (Redis, MongoDB)
5. **RabbitMQ cluster pattern** - stop_app/reset/join_cluster/start_app flow
6. **Redis Sentinel** - Master detection from host variables, separate systemd unit
7. **MongoDB ReplicaSet** - Priority-based member list, keyfile auth, localhost exception

---

## Performance Breakdown

### Before optimization (14:03 - 3 node)
| Phase | Duration | Notes |
|-------|----------|-------|
| Common role (**x4 plays**) | ~4:30 | Redundant: ran per service play via meta dependency |
| RabbitMQ | ~2:30 | Config deploy + cluster join + plugin enable |
| Redis | ~2:30 | Config + replication + Sentinel start |
| MongoDB | ~3:30 | Config + ReplicaSet init + primary election |
| Overhead | ~1:00 | daemon-reload, service restarts |

### After optimization (8:48 - 2 node, est. ~10:00 for 3 node)
| Phase | Duration | Notes |
|-------|----------|-------|
| Common role (**x1**) | ~0:13 | Fixed: removed from meta, Phase 1 handles it |
| RabbitMQ | ~2:30 | Unchanged |
| Redis | ~2:30 | Unchanged |
| MongoDB | ~2:30 | Unchanged |
| Overhead | ~1:00 | Unchanged |

### Optimizations applied
1. Removed `role: common` from all 7 role meta dependencies (was causing 4x re-run)
2. Added `when: tls_enabled` to certificates meta dependency (was adding ~4min even when TLS off)
3. Sysctl loop items still individual - could be consolidated to single file write for further gain

---

## Test Inventory

**Basic (test-basic-02):** Single node on anstst-02 (10.111.46.141)
**Advanced (test-advanced):** 3-node cluster on anstst-02/03/04 (10.111.46.141-143)

```
ansible_user: root
firewall_enabled: false
tls_enabled: false
```

---

## Next Steps

- [ ] Re-enable TLS and test SSL mode (basic then advanced)
- [ ] Vault integration for certificate management
- [ ] PostgreSQL Patroni HA testing
- [ ] Dragonfly + SeaweedFS testing
- [ ] Full end-to-end data-layer deployment
- [ ] Production inventory preparation
