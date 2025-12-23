#!/usr/bin/env bash
set -euo pipefail

# Prepare a node for ClickHouse Swarm deployment
# Run this on each worker node before joining the swarm
# Usage: ./hack/prepare-node.sh <manager-ip> [config-source-path]

MANAGER_IP="${1:-}"
CONFIG_SOURCE="${2:-./}"

if [[ -z "$MANAGER_IP" ]]; then
    echo "Usage: $0 <manager-ip> [config-source-path]"
    echo "  manager-ip: IP address of the Swarm manager node"
    echo "  config-source-path: Path to clickhouse config directory (default: ./)"
    exit 1
fi

echo "=== Preparing node for ClickHouse Swarm ==="

# Create directory structure
echo "Creating directories..."
sudo mkdir -p /opt/clickhouse/{config/common,config/templates,keeper,haproxy}
sudo mkdir -p /var/lib/clickhouse
sudo mkdir -p /var/lib/clickhouse-keeper

# Set permissions
echo "Setting permissions..."
sudo chown -R 101:101 /var/lib/clickhouse /var/lib/clickhouse-keeper
sudo chmod 755 /opt/clickhouse

# Copy configuration files from source
echo "Copying configuration files..."
sudo cp -r "${CONFIG_SOURCE}/config/common/"* /opt/clickhouse/config/common/
sudo cp -r "${CONFIG_SOURCE}/config/templates/"* /opt/clickhouse/config/templates/
sudo cp -r "${CONFIG_SOURCE}/keeper/"* /opt/clickhouse/keeper/
sudo cp -r "${CONFIG_SOURCE}/haproxy/"* /opt/clickhouse/haproxy/

# Verify Docker is installed
if ! command -v docker &> /dev/null; then
    echo "ERROR: Docker is not installed. Please install Docker first."
    exit 1
fi

# Join swarm if not already a member
if docker info --format '{{.Swarm.LocalNodeState}}' | grep -q "inactive"; then
    echo "Joining Swarm..."
    echo "Please run on the manager node:"
    echo "  docker swarm join-token worker"
    echo "Then paste the join command here."
else
    echo "Node is already part of a Swarm"
fi

echo ""
echo "=== Node preparation complete ==="
echo "Next steps:"
echo "1. Join the swarm using the token from the manager"
echo "2. Run ./hack/label-nodes.sh on the manager to assign labels"
