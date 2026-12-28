#!/usr/bin/env bash
# Forced command for the CI key: it can deploy a release tag and nothing else.
set -euo pipefail

REF=${SSH_ORIGINAL_COMMAND:-}
[[ $REF =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Only a release tag such as v1.0.0 is accepted"; exit 1; }

BASE=/opt/cairn-deploy
REPO=$BASE/repo
[ -d "$REPO/.git" ] || git clone -q https://github.com/mohamedibraham/cairn-deployment.git "$REPO"
git -C "$REPO" pull -q --ff-only

for f in nginx.conf docker-compose.prod.yaml backup.sh restore-test.sh deploy.sh; do
  cp "$REPO/vps/$f" "$BASE/vps/$f"
done
exec bash "$BASE/vps/deploy.sh" "$REF"
