#!/usr/bin/env bash
# Back up the Cairn database and uploaded files. Keeps the last 7 days.
set -euo pipefail
umask 077

BACKUP_DIR=/opt/cairn-deploy/backups
STAMP=$(date -u +%Y%m%d-%H%M%S)
mkdir -p "$BACKUP_DIR"
trap 'rm -f "$BACKUP_DIR"/*.partial' EXIT

docker exec cairn_pgdatabase sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' \
  > "$BACKUP_DIR/db-$STAMP.dump.partial"
mv "$BACKUP_DIR/db-$STAMP.dump.partial" "$BACKUP_DIR/db-$STAMP.dump"

docker exec cairn_backend tar -C /app/storage/uploads -czf - . \
  > "$BACKUP_DIR/uploads-$STAMP.tar.gz.partial"
mv "$BACKUP_DIR/uploads-$STAMP.tar.gz.partial" "$BACKUP_DIR/uploads-$STAMP.tar.gz"

find "$BACKUP_DIR" -type f \( -name 'db-*.dump' -o -name 'uploads-*.tar.gz' \) -mtime +6 -delete
echo "$(date -u +%FT%TZ) backup $STAMP completed"
