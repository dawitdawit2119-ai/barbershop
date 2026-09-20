# Barbershop Flutter Multi-Platform App

This Flutter app is the primary **source of truth** for **Customer App**, **Barber App**, and **Mobile Ops (Tablet Cashier)**.

For full architectural matrix across all client applications, see [`docs/PLATFORM_MATRIX.md`](../docs/PLATFORM_MATRIX.md).

## Capabilities

- **Customer App**: Live shop status, walk-in/remote queueing, haircut passport, Telebirr/CBE payment submission.
- **Barber Workspace App**: 1-tap stepper flow (`ARRIVED` -> `IN_SERVICE` -> `COMPLETE`), schedule, checkout sheet, haircut photos.
- **Mobile Front Desk / Cashier**: Tablet/phone ops.
- **Idempotent Offline Sync**: Client-side generation of `operationId` (UUID v4) queued mutations replayed via `/offline/operations/batch`.

## Running the app

```bash
flutter run
```
