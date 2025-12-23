#!/usr/bin/env bash
set -euo pipefail

# Verify ClickHouse Swarm deployment
# Usage: ./hack/verify-swarm.sh

echo "=== ClickHouse Swarm Verification ==="

FAILED=0

# Check all services are running
echo ""
echo "Checking services..."
EXPECTED_SERVICES=10  # 3 keepers + 6 clickhouse + 1 haproxy
RUNNING_SERVICES=$(docker stack services clickhouse --format '{{.Replicas}}' | grep -c "1/1" || true)

if [[ "$RUNNING_SERVICES" -eq "$EXPECTED_SERVICES" ]]; then
    echo "✓ All $EXPECTED_SERVICES services running"
else
    echo "✗ Only $RUNNING_SERVICES of $EXPECTED_SERVICES services running"
    docker stack services clickhouse
    FAILED=1
fi

# Check HAProxy
echo ""
echo "Checking HAProxy..."
if curl -sf http://localhost:8123/ping > /dev/null 2>&1; then
    echo "✓ HAProxy HTTP interface responding"
else
    echo "✗ HAProxy HTTP interface not responding"
    FAILED=1
fi

# Check HAProxy stats
echo ""
echo "Checking HAProxy backends..."
HEALTHY_BACKENDS=$(curl -sf http://localhost:8404/stats 2>/dev/null | grep -c "UP" || echo "0")
if [[ "$HEALTHY_BACKENDS" -ge 6 ]]; then
    echo "✓ $HEALTHY_BACKENDS healthy backends in HAProxy"
else
    echo "✗ Only $HEALTHY_BACKENDS healthy backends (expected at least 6)"
    FAILED=1
fi

# Check cluster connectivity
echo ""
echo "Checking ClickHouse cluster..."
CLUSTER_NODES=$(curl -sf "http://localhost:8123/?query=SELECT%20count()%20FROM%20system.clusters%20WHERE%20cluster='my_cluster'%20FORMAT%20TabSeparated" 2>/dev/null || echo "0")
if [[ "$CLUSTER_NODES" -eq 6 ]]; then
    echo "✓ Cluster has 6 nodes configured"
else
    echo "✗ Cluster has $CLUSTER_NODES nodes (expected 6)"
    FAILED=1
fi

# Check Keeper quorum
echo ""
echo "Checking Keeper quorum..."
KEEPER_OK=0
for port in 9181 9182 9183; do
    if echo "ruok" | nc -w 2 localhost $port 2>/dev/null | grep -q "imok"; then
        ((KEEPER_OK++))
    fi
done
if [[ "$KEEPER_OK" -ge 2 ]]; then
    echo "✓ Keeper quorum healthy ($KEEPER_OK/3 nodes responding)"
else
    echo "✗ Keeper quorum unhealthy ($KEEPER_OK/3 nodes responding)"
    FAILED=1
fi

# Summary
echo ""
echo "=== Verification Complete ==="
if [[ "$FAILED" -eq 0 ]]; then
    echo "✓ All checks passed"
    exit 0
else
    echo "✗ Some checks failed"
    exit 1
fi
