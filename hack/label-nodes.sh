#!/usr/bin/env bash
set -euo pipefail

# Label nodes for ClickHouse Swarm deployment
# Usage: ./hack/label-nodes.sh
#
# This script labels Swarm nodes for proper service placement.
# Adjust the node names (node1, node2, etc.) to match your environment.
#
# Minimum 3-node topology (HA):
#   - Each node gets 1 keeper + 2 ClickHouse servers (different shards)
#   - Replicas of same shard are on different nodes
#
# 6-node topology (ideal):
#   - Each node gets 1 keeper (nodes 1-3) + 1 ClickHouse server

echo "=== ClickHouse Swarm Node Labeling ==="
echo ""

# Detect available nodes
NODES=$(docker node ls --format '{{.Hostname}}' | sort)
NODE_COUNT=$(echo "$NODES" | wc -l)

echo "Detected $NODE_COUNT nodes: $NODES"
echo ""

# Convert to array
readarray -t NODE_ARRAY <<< "$NODES"

if [[ $NODE_COUNT -eq 1 ]]; then
    echo "Using 1-node topology (all services on single node - TEST ONLY)"
    echo "WARNING: This is not suitable for production HA deployment"
    # Single node gets ALL labels for all services
    docker node update \
        --label-add keeper=1 \
        --label-add keeper=2 \
        --label-add keeper=3 \
        --label-add shard=01 \
        --label-add shard=02 \
        --label-add shard=03 \
        --label-add replica=1 \
        --label-add replica=2 \
        "${NODE_ARRAY[0]}"
elif [[ $NODE_COUNT -eq 2 ]]; then
    echo "Using 2-node topology (TEST ONLY - no quorum tolerance)"
    echo "WARNING: This is not suitable for production HA deployment"
    # Node 0: keeper1, keeper3, all shard replica1
    docker node update \
        --label-add keeper=1 \
        --label-add keeper=3 \
        --label-add shard=01 \
        --label-add shard=02 \
        --label-add shard=03 \
        --label-add replica=1 \
        "${NODE_ARRAY[0]}"
    # Node 1: keeper2, all shard replica2
    docker node update \
        --label-add keeper=2 \
        --label-add shard=01 \
        --label-add shard=02 \
        --label-add shard=03 \
        --label-add replica=2 \
        "${NODE_ARRAY[1]}"
elif [[ $NODE_COUNT -ge 6 ]]; then
    echo "Using 6-node topology (1 service per node)"
    # Node 0: keeper1, shard01-replica1
    docker node update --label-add keeper=1 --label-add shard=01 --label-add replica=1 "${NODE_ARRAY[0]}"
    # Node 1: keeper2, shard01-replica2
    docker node update --label-add keeper=2 --label-add shard=01 --label-add replica=2 "${NODE_ARRAY[1]}"
    # Node 2: keeper3, shard02-replica1
    docker node update --label-add keeper=3 --label-add shard=02 --label-add replica=1 "${NODE_ARRAY[2]}"
    # Node 3: shard02-replica2
    docker node update --label-add shard=02 --label-add replica=2 "${NODE_ARRAY[3]}"
    # Node 4: shard03-replica1
    docker node update --label-add shard=03 --label-add replica=1 "${NODE_ARRAY[4]}"
    # Node 5: shard03-replica2
    docker node update --label-add shard=03 --label-add replica=2 "${NODE_ARRAY[5]}"
else
    echo "Using 3-node topology (multiple services per node)"
    # Node 0: keeper1, shard01-replica1, shard02-replica2, shard03-replica1
    docker node update --label-add keeper=1 --label-add shard=01 --label-add replica=1 "${NODE_ARRAY[0]}"
    docker node update --label-add shard=02 --label-add replica=2 "${NODE_ARRAY[0]}"
    docker node update --label-add shard=03 --label-add replica=1 "${NODE_ARRAY[0]}"
    
    # Node 1: keeper2, shard01-replica2, shard02-replica1, shard03-replica2
    docker node update --label-add keeper=2 --label-add shard=01 --label-add replica=2 "${NODE_ARRAY[1]}"
    docker node update --label-add shard=02 --label-add replica=1 "${NODE_ARRAY[1]}"
    docker node update --label-add shard=03 --label-add replica=2 "${NODE_ARRAY[1]}"
    
    # Node 2: keeper3
    docker node update --label-add keeper=3 "${NODE_ARRAY[2]}"
fi

echo ""
echo "=== Labels Applied ==="
docker node ls -q | xargs -I {} docker node inspect --format '{{.Description.Hostname}}: {{.Spec.Labels}}' {}
