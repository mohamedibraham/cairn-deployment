#!/usr/bin/env bash
# Deploy a tagged Cairn release on the VPS. Usage: deploy.sh v1.0.0
set -euo pipefail
REF=${1:?usage: deploy.sh <tag>}
DEPLOY_DIR=/opt/cairn-deploy/vps

chmod +x "$DEPLOY_DIR"/*.sh
"$DEPLOY_DIR/backup.sh"

cd /opt/cairn
git fetch --tags origin
git checkout --detach "refs/tags/$REF"

cd infrastructure
docker compose -f docker-compose.yaml -f "$DEPLOY_DIR/docker-compose.prod.yaml" \
  --profile monitoring up -d --build --wait --wait-timeout 600

docker exec cairn_nginx nginx -t
docker exec cairn_nginx nginx -s reload
docker image prune -f
echo "Deployed $REF"
