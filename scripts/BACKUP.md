# Backup & recovery

## Manual backup

```bash
./scripts/backup.sh
```

Creates a timestamped folder under `backups/` with Postgres dump and MinIO status.

## Restore

```bash
./scripts/restore.sh <timestamp>
```

## Scheduled backups (cron example)

```cron
0 2 * * * cd /path/to/barbershop && BACKUP_DIR=/var/backups/barbershop ./scripts/backup.sh >> /var/log/barbershop-backup.log 2>&1
```

Run Flyway migrations (including V19) before relying on multi-line PO or tax columns in production.
