# Barbershop Operating System (OS)

Enterprise-grade multi-tenant barbershop management and customer booking platform optimized for Ethiopia and global markets.

Built with **Spring Boot 3**, **MinIO**, **PostgreSQL 16**, **Redis 7**, and **Flutter 3**.

---

## Technical Stack Architecture

```
                  ┌──────────────────────────────────────────────────┐
                  │          Flutter Multi-Platform Frontend         │
                  │   (Customer App | Barber App | Admin Web/Flutter) │
                  └────────────────────────┬─────────────────────────┘
                                           │ REST / WebSocket
                                           v
                  ┌──────────────────────────────────────────────────┐
                  │         Spring Boot 3 Modular Backend            │
                  │   (Booking, Queue, POS, Inventory, AI, Media)    │
                  └──────┬─────────────────┬──────────────────┬──────┘
                         │                 │                  │
                         v                 v                  v
                 ┌───────────────┐ ┌───────────────┐ ┌────────────────┐
                 │ PostgreSQL 16 │ │    Redis 7    │ │  MinIO Storage │
                 │  (Relational) │ │ (Live Queue)  │ │ (Haircut Photos│
                 └───────────────┘ └───────────────┘ └────────────────┘
```

---

## Key Features

1. **Smart Walk-in & Remote Queue**: Real-time position tracking and estimated wait times broadcast via WebSocket STOMP.
2. **Customer Haircut Passport**: Photos stored securely on **MinIO** object storage alongside guard sizes (`#1 Low Fade`), neckline, and natural beard line notes.
3. **Barber 1-Tap Ultra-Fast Workspace**: High-contrast single-tap action transitions (`MARK ARRIVED` $\rightarrow$ `START SERVICE` $\rightarrow$ `COMPLETE`).
4. **Auto-Depleting Inventory Engine**: Automatically deducts blades, aftershave, and towels per haircut and raises low-stock alerts.
5. **Staff Economics & Commission Engine**: Math calculation models for Commission %, Fixed Salary, Chair Rental, and Hybrid arrangements.
6. **AI Haircut Style Recommendations**: Face-shape matching percentages linked to specialist barber portfolios.
7. **Digital Waitlist Slot Recovery**: Offers cancelled slots automatically to waitlisted customers.
8. **Local Ethiopian Payments & POS**: Telebirr, CBE Birr, Cash, and Chapa integration endpoints.

---

## Getting Started

### Prerequisites
- Docker & Docker Compose
- Java 17 / 21 JDK
- Flutter SDK 3.x

### Quick Start Commands

```bash
# 1. Start Docker Infrastructure (PostgreSQL, Redis, MinIO)
make up

# 2. Run Spring Boot Backend (API: http://localhost:8080/api/v1)
make boot-backend
# Or manually (must use local profile — Docker Postgres is on host port 5436, not 5432):
# cd backend && ./gradlew bootRun --args='--spring.profiles.active=local'

# 3. Launch Flutter App (Customer + Barber; Admin also in-app or via web)
make run-flutter

# Optional: Next.js admin dashboard (run once: make install-web)
make run-admin-web    # http://localhost:3000
```

### Frontends & Platform Matrix

For detailed platform boundaries and source of truth responsibilities, see [`docs/PLATFORM_MATRIX.md`](docs/PLATFORM_MATRIX.md).

| App | Stack | Primary Role (Source of Truth) | How to run | Default Login |
|---|---|---|---|---|
| **frontend** | Flutter | **Customer, Barber, Mobile Ops** | `make run-flutter` | `samuel@customer.et` / `dawit@kemekem.et` |
| **admin-web** | Next.js 14 | **Full Admin ERP** (Owner, Branch Manager, Super Admin) | `make run-admin-web` | `admin@kemekem.et` / `password123` |
| **barber-pwa** | Vite + React PWA | **Lightweight Barber Emergency Fallback** | `cd barber-pwa && pnpm dev` | `dawit@kemekem.et` / `password123` |


### Integrated Demo Flow (Flutter ↔ Backend)

After starting infrastructure and the backend, the Flutter app loads **live data** from the API:

| App tab | Wired endpoints |
|---|---|
| **Customer** | Live shop, join/leave queue, haircut passport, Leul Verifier payment submit |
| **Barber** | Next appointment, 1-tap status (ARRIVED → IN_SERVICE → COMPLETED), queue metrics, AI assistant |
| **Admin** | Multi-branch overview, live chair matrix, pending payments verify/reject, inventory, staff payouts |

Demo seed data (Flyway V7): Samuel Abera customer, today's 10:30 appointment with Dawit, 3-person queue at Bole branch.

### Authentication (JWT + RBAC)

All API endpoints require a JWT except `/auth/login` and payment webhooks. Demo password for all accounts: **`password123`**

| Email | Role | Default app |
|---|---|---|
| `samuel@customer.et` | CUSTOMER | Customer |
| `dawit@kemekem.et` | BARBER | Barber |
| `reception@kemekem.et` | RECEPTIONIST | Admin (verifier) |
| `admin@kemekem.et` | ADMIN | All tabs |
| `owner@kemekem.et` | OWNER | All tabs |
| `superadmin@barbershop.et` | SUPER_ADMIN | Platform tenant console (`/platform/tenants`) |

```bash
# Verify backend is up
curl http://localhost:8080/api/v1/liveshop/22222222-2222-2222-2222-222222222222
curl http://localhost:8080/api/v1/appointments/barber/44444444-4444-4444-4444-111111111111/next
```

### POS end-to-end flow

Barber 1-tap: **ARRIVED → START SERVICE → CHECKOUT & COMPLETE**

Completing a service atomically:
1. Creates a POS order (payment recorded)
2. Depletes inventory consumables for the service
3. Adds a haircut history record
4. Marks the appointment COMPLETED
5. Returns barber commission estimate

### Customer booking flow

From the Customer app, tap **BOOK NOW**:

1. Choose branch (Bole, Kazanchis, CMC)
2. Choose service
3. Choose barber or **Any Available Barber** (fastest slot)
4. Pick date & time
5. Confirm booking

Login as `samuel@customer.et` / `password123` — customer profile is linked automatically.

### Admin CRUD (Manage tab)

Login as `admin@kemekem.et` / `password123`, open the **Manage** tab to:

- Add/edit/delete **services** per branch
- Add/edit **barbers** (compensation, availability)
- View/toggle **weekly schedules** (Mon–Sat 08:00–20:00 default)

Slot calculation now respects barber schedules — inactive days return no slots, and available times are limited to each barber's working hours.

### Accessing MinIO Object Storage
- MinIO Web Console: `http://localhost:9001`
- Root Credentials: `minioadmin` / `minioadminpassword`
