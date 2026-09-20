# Barbershop Admin Web (Next.js 14 ERP)

This Next.js 14 web application is the primary **source of truth** for **Full Administrative ERP**:
- **Owner**: Executive analytics, multi-branch metrics, financial reporting.
- **Branch Manager**: Staff scheduling, inventory procurement & auto-depletion, payroll & commission engine, review management.
- **Super Admin**: Platform Tenant Console (`/platform/tenants`), system audit logs, global configuration.

For the complete platform source of truth breakdown, see [`docs/PLATFORM_MATRIX.md`](../docs/PLATFORM_MATRIX.md).

## Running locally

```bash
pnpm install
pnpm run dev      # http://localhost:3000
pnpm run build    # Production build
```
