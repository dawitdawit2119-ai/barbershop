# Production Deployment Guide

## Architecture

```
Internet → Reverse proxy (TLS) → admin-web :3000
                              → backend   :8080 /api/v1
                                        ↓
                              postgres · redis · minio
```

## Environment matrix

| Variable | Local (compose) | Production |
|----------|-----------------|------------|
| `SPRING_PROFILES_ACTIVE` | default / local | `prod` |
| `JWT_SECRET` | dev default in `application.yml` | **Required** — 32+ char random |
| `CHAPA_SECRET_KEY` | mock | **Required** — live Chapa key |
| `CHAPA_CALLBACK_URL` | localhost | Public HTTPS webhook URL |
| `NEXT_PUBLIC_API_URL` | `http://localhost:8090/api/v1` | Public API base URL |
| `DB_*` | compose defaults | Strong credentials, no public port |

## Quick start (production compose)

```bash
cp .env.prod.example .env.prod
# Edit .env.prod with real secrets

docker compose -f docker-compose.yml -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

Prod overlay:
- Hides Postgres/Redis/MinIO host ports
- Enables `application-prod.yml` (JSON logs, externalized secrets)
- Backend healthcheck before admin-web starts
- Container restart policies and memory limits

## Health checks

| Endpoint | Access | Purpose |
|----------|--------|---------|
| `GET /api/v1/actuator/health` | Public | Load balancer / compose health |
| `GET /api/v1/actuator/prometheus` | ADMIN/OWNER JWT | Metrics scrape |
| `GET /api/v1/actuator/info` | Public | Build info |

Custom indicators: PostgreSQL, Redis, MinIO bucket.

## Migrations

Flyway runs automatically on backend startup. **Never** skip migrations in production.

To verify pending migrations:

```bash
docker logs barbershop-backend 2>&1 | grep -i flyway
```

## Backups

See [scripts/BACKUP.md](../scripts/BACKUP.md) for PostgreSQL backup/restore.

Schedule daily:

```bash
./scripts/backup.sh
```

Test restore on a staging database before relying on backups.

## Rollback

### Application rollback

```bash
# Pin to previous image tag
docker compose -f docker-compose.yml -f docker-compose.prod.yml pull backend:previous-tag
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d backend
```

### Database rollback

Flyway does not support automatic down migrations. Options:

1. Restore from backup (`scripts/restore.sh`)
2. Forward-fix with a new migration

**Do not** use `flyway clean` in production.

## CI/CD

- **Backend:** `.github/workflows/backend-ci.yml` — `./gradlew test` on push
- **Admin web:** `.github/workflows/admin-web-ci.yml` — `pnpm build`
- **Release:** `.github/workflows/release.yml` — build Docker images on version tags

## Monitoring

Sample Prometheus config: [monitoring/prometheus.yml](../monitoring/prometheus.yml)

Key metrics:
- `barbershop_bookings_created_total`
- `barbershop_bookings_conflicts_total`
- `barbershop_payments_succeeded_total`
- `barbershop_payments_failed_total`

## TLS

Terminate TLS at nginx/Caddy/Traefik in front of compose. Do not expose backend/admin ports directly on the public internet without a reverse proxy.
