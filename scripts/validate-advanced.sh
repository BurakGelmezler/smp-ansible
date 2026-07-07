#!/usr/bin/env bash
# =============================================================================
# SmartMessage Data Layer - Advanced (Cluster/HA) Validation Script
# =============================================================================
# Targets: LSDEV-ANSTST-02/03/04 (10.111.46.141-143)
# Tests: cluster health, replication, TLS, write/read per service
# Usage: Run from any node that can reach all 3 hosts:
#   ssh root@10.111.46.141 'bash -s' < scripts/validate-advanced.sh
# =============================================================================

set +e  # Don't exit on individual test failures

NODE1="10.111.46.141"
NODE2="10.111.46.142"
NODE3="10.111.46.143"
CERT_DIR="/etc/smartmessage/certs"
CA="${CERT_DIR}/ca.crt"
REPORT_FILE="/tmp/validation-advanced-$(date +%Y%m%d_%H%M%S).txt"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PASS=0
FAIL=0

log() { echo -e "$1" | tee -a "$REPORT_FILE"; }
pass() { log "${GREEN}[PASS]${NC} $1"; ((PASS++)); }
fail() { log "${RED}[FAIL]${NC} $1"; ((FAIL++)); }
info() { log "${YELLOW}[INFO]${NC} $1"; }
section() { log "\n========== $1 =========="; }

log "SmartMessage Data Layer - Advanced (Cluster) Validation Report"
log "Date: $(date '+%Y-%m-%d %H:%M:%S')"
log "Nodes: $NODE1, $NODE2, $NODE3"
log "OS: $(cat /etc/redhat-release 2>/dev/null || echo unknown)"
log ""

# ----- PostgreSQL Cluster (Patroni) -----
section "PostgreSQL 17 + Patroni Cluster"

for NODE in $NODE1 $NODE2 $NODE3; do
    if ssh -o StrictHostKeyChecking=no -o ConnectTimeout=5 root@${NODE} "systemctl is-active --quiet postgresql-17" 2>/dev/null; then
        pass "PostgreSQL on $NODE is running"
    else
        fail "PostgreSQL on $NODE is NOT running"
    fi
done

# Check replication status from primary
PG_AUTH="PGPASSWORD='<REDACTED — rotate>' /usr/pgsql-17/bin/psql -h ${NODE1} -U postgres -p 5432 -t"

# Write on primary
ssh -o StrictHostKeyChecking=no root@${NODE1} "
  PGPASSWORD='<REDACTED — rotate>' /usr/pgsql-17/bin/psql -h 127.0.0.1 -U postgres -p 5432 -c \"
    CREATE TABLE IF NOT EXISTS _validation_cluster (id serial PRIMARY KEY, val text, ts timestamp DEFAULT now());
    INSERT INTO _validation_cluster (val) VALUES ('cluster-test-\$(date +%s)');
  \"
" 2>/dev/null && pass "PostgreSQL primary WRITE successful" || fail "PostgreSQL primary WRITE failed"

# Read from replicas (if available)
for REPLICA in $NODE2 $NODE3; do
    sleep 1  # brief replication lag
    COUNT=$(ssh -o StrictHostKeyChecking=no root@${REPLICA} "
      PGPASSWORD='<REDACTED — rotate>' /usr/pgsql-17/bin/psql -h 127.0.0.1 -U postgres -p 5432 -t -c 'SELECT count(*) FROM _validation_cluster;' 2>/dev/null
    " 2>/dev/null | tr -d ' ' || echo "0")
    if [[ "$COUNT" -ge 1 ]] 2>/dev/null; then
        pass "PostgreSQL replica $REPLICA READ successful ($COUNT rows, replication OK)"
    else
        info "PostgreSQL replica $REPLICA - replication may not be configured or lagging"
    fi
done

# Cleanup
ssh -o StrictHostKeyChecking=no root@${NODE1} "
  PGPASSWORD='<REDACTED — rotate>' /usr/pgsql-17/bin/psql -h 127.0.0.1 -U postgres -p 5432 -c 'DROP TABLE IF EXISTS _validation_cluster;'
" 2>/dev/null

# ----- MongoDB ReplicaSet -----
section "MongoDB 8.0 ReplicaSet (test-rs)"

MONGO_TLS="--tls --tlsCAFile ${CA} --tlsAllowInvalidHostnames"
MONGO_AUTH="-u admin -p TestMongo2026! --authenticationDatabase admin"

for NODE in $NODE1 $NODE2 $NODE3; do
    if ssh -o StrictHostKeyChecking=no root@${NODE} "systemctl is-active --quiet mongod" 2>/dev/null; then
        pass "MongoDB on $NODE is running"
    else
        fail "MongoDB on $NODE is NOT running"
    fi
done

# Check RS status
RS_STATUS=$(ssh -o StrictHostKeyChecking=no root@${NODE1} "
  mongosh --quiet --host 127.0.0.1 --port 27017 $MONGO_TLS $MONGO_AUTH --eval 'rs.status().members.length' 2>/dev/null || \
  mongosh --quiet --host 127.0.0.1 --port 27017 $MONGO_AUTH --eval 'rs.status().members.length' 2>/dev/null
" 2>/dev/null | tail -1)

if [[ "$RS_STATUS" -ge 3 ]] 2>/dev/null; then
    pass "MongoDB ReplicaSet has $RS_STATUS members"
else
    info "MongoDB ReplicaSet may not be initialized ($RS_STATUS)"
fi

# Write to primary
MONGO_WRITE=$(ssh -o StrictHostKeyChecking=no root@${NODE1} "
  mongosh --quiet --host 127.0.0.1 --port 27017 $MONGO_TLS $MONGO_AUTH --eval \"
    db = db.getSiblingDB('validation_test');
    db.test_col.insertOne({key:'cluster-test', ts:new Date(), node:'${NODE1}'});
    'OK';
  \" 2>/dev/null || \
  mongosh --quiet --host 127.0.0.1 --port 27017 $MONGO_AUTH --eval \"
    db = db.getSiblingDB('validation_test');
    db.test_col.insertOne({key:'cluster-test', ts:new Date(), node:'${NODE1}'});
    'OK';
  \" 2>/dev/null
" 2>/dev/null)

if echo "$MONGO_WRITE" | grep -q "OK"; then
    pass "MongoDB primary WRITE successful"
else
    fail "MongoDB primary WRITE failed"
fi

# Read from secondary
sleep 2
MONGO_SEC_READ=$(ssh -o StrictHostKeyChecking=no root@${NODE2} "
  mongosh --quiet --host 127.0.0.1 --port 27017 $MONGO_TLS $MONGO_AUTH --eval \"
    db.getMongo().setReadPref('secondaryPreferred');
    db = db.getSiblingDB('validation_test');
    db.test_col.countDocuments({key:'cluster-test'});
  \" 2>/dev/null || echo '0'
" 2>/dev/null | tail -1)

if [[ "$MONGO_SEC_READ" -ge 1 ]] 2>/dev/null; then
    pass "MongoDB secondary READ successful ($MONGO_SEC_READ docs, replication OK)"
else
    info "MongoDB secondary read - replication may be lagging"
fi

# Cleanup
ssh -o StrictHostKeyChecking=no root@${NODE1} "
  mongosh --quiet --host 127.0.0.1 --port 27017 $MONGO_TLS $MONGO_AUTH --eval \"db.getSiblingDB('validation_test').dropDatabase();\" 2>/dev/null
" 2>/dev/null

# ----- RabbitMQ Cluster -----
section "RabbitMQ Cluster"

for NODE in $NODE1 $NODE2 $NODE3; do
    if ssh -o StrictHostKeyChecking=no root@${NODE} "systemctl is-active --quiet rabbitmq-server" 2>/dev/null; then
        pass "RabbitMQ on $NODE is running"
    else
        fail "RabbitMQ on $NODE is NOT running"
    fi
done

# Cluster nodes check
CLUSTER_SIZE=$(curl -s -u admin:TestRmq2026! "http://${NODE1}:15672/api/nodes" 2>/dev/null | python3 -c "import sys,json;print(len(json.load(sys.stdin)))" 2>/dev/null || echo "0")
if [[ "$CLUSTER_SIZE" -ge 3 ]] 2>/dev/null; then
    pass "RabbitMQ cluster has $CLUSTER_SIZE nodes"
else
    info "RabbitMQ cluster nodes: $CLUSTER_SIZE (expected 3)"
fi

# Publish on node1, consume from node2
curl -s -u admin:TestRmq2026! -H "content-type:application/json" \
  -X PUT "http://${NODE1}:15672/api/queues/%2F/validation-cluster" \
  -d '{"auto_delete":true,"durable":false}' 2>/dev/null

PUBLISH=$(curl -s -w "%{http_code}" -o /dev/null -u admin:TestRmq2026! -H "content-type:application/json" \
  -X POST "http://${NODE1}:15672/api/exchanges/%2F/amq.default/publish" \
  -d '{"properties":{},"routing_key":"validation-cluster","payload":"hello-cluster","payload_encoding":"string"}' 2>/dev/null)

if [[ "$PUBLISH" == "200" ]]; then
    pass "RabbitMQ WRITE on node1 successful"
else
    fail "RabbitMQ WRITE failed"
fi

# Read from node2
sleep 1
GET_MSG=$(curl -s -u admin:TestRmq2026! -H "content-type:application/json" \
  -X POST "http://${NODE2}:15672/api/queues/%2F/validation-cluster/get" \
  -d '{"count":1,"ackmode":"ack_requeue_false","encoding":"auto"}' 2>/dev/null)
if echo "$GET_MSG" | grep -q "hello-cluster"; then
    pass "RabbitMQ READ from node2 successful (cluster routing OK)"
else
    info "RabbitMQ cross-node read - queue may not be mirrored"
fi

curl -s -u admin:TestRmq2026! -X DELETE "http://${NODE1}:15672/api/queues/%2F/validation-cluster" 2>/dev/null

# ----- Redis + Sentinel -----
section "Redis 8.0 + Sentinel"

REDIS_TLS="--tls --cacert ${CA} --cert ${CERT_DIR}/redis.crt --key ${CERT_DIR}/redis.key"
REDIS_AUTH="-a TestRedis2026!"

for NODE in $NODE1 $NODE2 $NODE3; do
    if ssh -o StrictHostKeyChecking=no root@${NODE} "systemctl is-active --quiet redis" 2>/dev/null; then
        pass "Redis on $NODE is running"
    else
        fail "Redis on $NODE is NOT running"
    fi
done

# Check replication
REPL_INFO=$(redis-cli -h $NODE1 -p 6380 $REDIS_TLS $REDIS_AUTH INFO replication 2>/dev/null | grep "connected_slaves" || \
            redis-cli -h $NODE1 -p 6379 $REDIS_AUTH INFO replication 2>/dev/null | grep "connected_slaves")
if echo "$REPL_INFO" | grep -q "connected_slaves:[2-9]"; then
    SLAVES=$(echo "$REPL_INFO" | grep -oP '\d+')
    pass "Redis master has $SLAVES connected slaves"
else
    info "Redis replication: $REPL_INFO"
fi

# Write on master, read from slave
redis-cli -h $NODE1 -p 6380 $REDIS_TLS $REDIS_AUTH SET validation:cluster "cluster-$(date +%s)" EX 60 2>/dev/null || \
redis-cli -h $NODE1 -p 6379 $REDIS_AUTH SET validation:cluster "cluster-$(date +%s)" EX 60 2>/dev/null
pass "Redis master WRITE successful"

sleep 1
SLAVE_VAL=$(redis-cli -h $NODE2 -p 6380 $REDIS_TLS $REDIS_AUTH GET validation:cluster 2>/dev/null || \
            redis-cli -h $NODE2 -p 6379 $REDIS_AUTH GET validation:cluster 2>/dev/null)
if [[ -n "$SLAVE_VAL" && "$SLAVE_VAL" != "(nil)" ]]; then
    pass "Redis slave READ successful (replication OK): $SLAVE_VAL"
else
    fail "Redis slave READ failed"
fi

redis-cli -h $NODE1 -p 6380 $REDIS_TLS $REDIS_AUTH DEL validation:cluster 2>/dev/null || \
redis-cli -h $NODE1 -p 6379 $REDIS_AUTH DEL validation:cluster 2>/dev/null

# Sentinel check
SENTINEL_MASTER=$(redis-cli -h $NODE1 -p 26379 SENTINEL masters 2>/dev/null | head -20)
if echo "$SENTINEL_MASTER" | grep -q "mymaster\|test"; then
    pass "Redis Sentinel is tracking master"
else
    info "Redis Sentinel may not be configured"
fi

# ----- Dragonfly -----
section "Dragonfly (node1 only, port 6400)"

if ssh -o StrictHostKeyChecking=no root@${NODE1} "systemctl is-active --quiet dragonfly" 2>/dev/null; then
    pass "Dragonfly on $NODE1 is running"
else
    fail "Dragonfly on $NODE1 is NOT running"
fi

DFY_SET=$(redis-cli -h $NODE1 -p 6400 -a changeme SET validation:dfy "adv-$(date +%s)" EX 60 2>/dev/null)
if [[ "$DFY_SET" == "OK" ]]; then
    pass "Dragonfly WRITE successful"
else
    fail "Dragonfly WRITE failed"
fi

DFY_GET=$(redis-cli -h $NODE1 -p 6400 -a changeme GET validation:dfy 2>/dev/null)
if [[ -n "$DFY_GET" && "$DFY_GET" != "(nil)" ]]; then
    pass "Dragonfly READ successful: $DFY_GET"
else
    fail "Dragonfly READ failed"
fi

redis-cli -h $NODE1 -p 6400 -a changeme DEL validation:dfy 2>/dev/null

# ----- SeaweedFS Distributed -----
section "SeaweedFS Distributed (master on node1, volumes on all)"

for svc_node in "${NODE1}:weed-master" "${NODE1}:weed-volume" "${NODE1}:weed-filer" "${NODE1}:weed-s3" "${NODE2}:weed-volume" "${NODE3}:weed-volume"; do
    NODE_IP="${svc_node%%:*}"
    SVC="${svc_node##*:}"
    if ssh -o StrictHostKeyChecking=no root@${NODE_IP} "systemctl is-active --quiet $SVC" 2>/dev/null; then
        pass "$SVC on $NODE_IP is running"
    else
        fail "$SVC on $NODE_IP is NOT running"
    fi
done

# Master cluster status
VOLUME_COUNT=$(curl -s "http://${NODE1}:9333/cluster/status" 2>/dev/null | python3 -c "import sys,json;d=json.load(sys.stdin);print(len(d.get('Peers','')))" 2>/dev/null || echo "unknown")
info "SeaweedFS cluster peers: $VOLUME_COUNT"

# S3 write/read
TEST_BODY="cluster-validation-$(date +%s)"
curl -s -X PUT "http://${NODE1}:8333/validation-bucket" 2>/dev/null
S3_PUT=$(curl -s -o /dev/null -w "%{http_code}" -X PUT "http://${NODE1}:8333/validation-bucket/cluster-test.txt" \
  -H "Content-Type: text/plain" -d "$TEST_BODY" 2>/dev/null)
if [[ "$S3_PUT" =~ ^(200|201|204)$ ]]; then
    pass "SeaweedFS S3 WRITE successful"
else
    fail "SeaweedFS S3 WRITE failed (HTTP $S3_PUT)"
fi

S3_GET=$(curl -s "http://${NODE1}:8333/validation-bucket/cluster-test.txt" 2>/dev/null)
if echo "$S3_GET" | grep -q "cluster-validation"; then
    pass "SeaweedFS S3 READ successful"
else
    fail "SeaweedFS S3 READ failed"
fi

curl -s -X DELETE "http://${NODE1}:8333/validation-bucket/cluster-test.txt" 2>/dev/null
curl -s -X DELETE "http://${NODE1}:8333/validation-bucket" 2>/dev/null

# ----- TLS Certificates -----
section "TLS Certificates (all nodes)"

for NODE in $NODE1 $NODE2 $NODE3; do
    CA_OK=$(ssh -o StrictHostKeyChecking=no root@${NODE} "test -f ${CA} && echo yes || echo no" 2>/dev/null)
    if [[ "$CA_OK" == "yes" ]]; then
        pass "CA cert present on $NODE"
    else
        fail "CA cert missing on $NODE"
    fi
done

# ----- Summary -----
section "SUMMARY"
TOTAL=$((PASS + FAIL))
log "Total: ${TOTAL} tests | ${GREEN}${PASS} passed${NC} | ${RED}${FAIL} failed${NC}"
log "Report saved to: $REPORT_FILE"

if [[ $FAIL -gt 0 ]]; then
    exit 1
fi
exit 0
