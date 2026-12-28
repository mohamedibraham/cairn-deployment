#!/usr/bin/env bash
# Restore the latest backup into a temporary database. The live database is not touched.
set -euo pipefail

BACKUP_DIR=/opt/cairn-deploy/backups
DUMP=$(ls -1t "$BACKUP_DIR"/db-*.dump | head -n 1)
ARCHIVE=$(ls -1t "$BACKUP_DIR"/uploads-*.tar.gz | head -n 1)
TEST_DB=cairn_restore_test

pg() { docker exec -i cairn_pgdatabase sh -c "$1"; }
cleanup() { pg "dropdb -U \"\$POSTGRES_USER\" --if-exists $TEST_DB"; }
trap cleanup EXIT

cleanup
pg "createdb -U \"\$POSTGRES_USER\" $TEST_DB"
pg "pg_restore -U \"\$POSTGRES_USER\" -d $TEST_DB --exit-on-error" < "$DUMP"

echo "Restored: $DUMP"
pg "psql -U \"\$POSTGRES_USER\" -d $TEST_DB -c \"select count(*) as tables from information_schema.tables where table_schema='public';\""
echo "Files in $ARCHIVE: $(tar -tzf "$ARCHIVE" | grep -vc '/$')"
