#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKUP_DIR="${BACKUP_DIR:-$ROOT_DIR/backups}"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
TARGET="$BACKUP_DIR/$TIMESTAMP"

mkdir -p "$TARGET"

echo "Backing up PostgreSQL..."
docker compose -f "$ROOT_DIR/docker-compose.yml" exec -T postgres \
  pg_dump -U "${DB_USER:-barbershop_user}" "${DB_NAME:-barbershop_db}" \
  > "$TARGET/postgres.sql"

echo "Backing up MinIO volume snapshot metadata..."
docker compose -f "$ROOT_DIR/docker-compose.yml" ps minio > "$TARGET/minio.status.txt" 2>&1 || true

cat > "$TARGET/README.txt" <<EOF
Barbershop backup created at $TIMESTAMP
Restore Postgres: ./scripts/restore.sh $TIMESTAMP
EOF

echo "Backup complete: $TARGET"
