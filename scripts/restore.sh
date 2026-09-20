#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <backup_timestamp_or_path>"
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INPUT="$1"
if [[ -d "$INPUT" ]]; then
  BACKUP_PATH="$INPUT"
else
  BACKUP_PATH="$ROOT_DIR/backups/$INPUT"
fi

SQL_FILE="$BACKUP_PATH/postgres.sql"
if [[ ! -f "$SQL_FILE" ]]; then
  echo "Missing $SQL_FILE"
  exit 1
fi

echo "Restoring PostgreSQL from $SQL_FILE ..."
docker compose -f "$ROOT_DIR/docker-compose.yml" exec -T postgres \
  psql -U "${DB_USER:-barbershop_user}" -d "${DB_NAME:-barbershop_db}" < "$SQL_FILE"

echo "Restore complete."
