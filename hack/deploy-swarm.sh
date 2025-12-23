#!/usr/bin/env bash
set -euo pipefail

# Deploy ClickHouse to Docker Swarm
# Usage: ./hack/deploy-swarm.sh [password]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
PASSWORD="${1:-}"

echo "=== ClickHouse Swarm Deployment ==="

# Check if running on manager
if ! docker info --format '{{.Swarm.ControlAvailable}}' | grep -q "true"; then
    echo "ERROR: This script must be run on a Swarm manager node"
    exit 1
fi

# Create secret if not exists
if ! docker secret ls | grep -q "clickhouse_password"; then
    if [[ -z "$PASSWORD" ]]; then
        echo "Enter ClickHouse password (will be stored as Docker secret):"
        read -s PASSWORD
    fi
    echo -n "$PASSWORD" | docker secret create clickhouse_password -
    echo "Secret 'clickhouse_password' created"
else
    echo "Secret 'clickhouse_password' already exists"
fi

# Label nodes
echo "Labeling nodes..."
"${SCRIPT_DIR}/label-nodes.sh"

# Deploy stack
echo "Deploying stack..."
docker stack deploy -c "${PROJECT_DIR}/docker-compose-swarm.yml" clickhouse

echo ""
echo "=== Deployment initiated ==="
echo "Monitor with: docker stack services clickhouse"
echo "View logs with: docker service logs -f clickhouse_<service>"
