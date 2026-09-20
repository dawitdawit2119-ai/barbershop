# Barber Web PWA (Lightweight Emergency Fallback)

This web PWA is intentionally a **lightweight subset** of the Barber Workspace, serving as an **emergency fallback** for barbers when the primary mobile device or Flutter app is unavailable.

## Source of Truth Architecture

For the complete platform matrix and source of truth breakdown, see [`docs/PLATFORM_MATRIX.md`](../docs/PLATFORM_MATRIX.md).

- **Primary Barber App**: Flutter (`frontend/lib/apps/barber/`) - `make run-flutter`
- **Emergency Fallback PWA**: `barber-pwa` - Lightweight 1-tap stepper + schedule + IndexedDB offline sync with idempotent `operationId` batch replay.

## Getting Started

```bash
pnpm install
pnpm run dev      # http://localhost:5173
pnpm run build    # Production PWA build
```
