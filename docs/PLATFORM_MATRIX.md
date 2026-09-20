# Platform Source of Truth & Architecture Matrix

This document defines the authoritative source of truth for features, user roles, and platform responsibilities across the Barbershop OS client ecosystem.

---

## Architecture Matrix

| Domain / User Role | Primary Platform (Source of Truth) | Fallback / Emergency Platform | Platform Responsibilities & Scope |
|---|---|---|---|
| **Customer** | **Flutter (`frontend`)** | N/A | Customer self-service: branch discovery, appointment booking, remote queue tracking, haircut passport, payment verification submit (Telebirr/CBE Birr/Chapa). |
| **Barber** | **Flutter (`frontend`)** | **PWA (`barber-pwa`)** | Barber operations: 1-tap workspace stepper (ARRIVED $\rightarrow$ IN_SERVICE $\rightarrow$ COMPLETE), today's schedule, haircut notes & photos, queue position management. PWA serves as a lightweight emergency fallback for offline/browser access when mobile devices are unavailable. |
| **Mobile Ops / Front Desk** | **Flutter (`frontend`)** | N/A | Mobile cashier & front desk management on tablets/smartphones. |
| **Owner** | **Next.js (`admin-web`)** | N/A | Full administrative ERP: executive analytics, branch financials, multi-branch performance overview, tenant subscription management. |
| **Branch Manager** | **Next.js (`admin-web`)** | N/A | Operations ERP: staff scheduling, inventory procurement & auto-depletion rules, payroll calculation, review management. |
| **Super Admin** | **Next.js (`admin-web`)** | N/A | Platform Tenant Console (`/platform/tenants`), system audit logs, global system configuration. |

---

## Detailed Platform Scope Definitions

### 1. Flutter Multi-Platform (`frontend`)
- **Target Audience**: Customers, Barbers, Mobile Ops / Cashiers.
- **Form Factors**: Android, iOS, Tablet / Front Desk.
- **Key Modules**:
  - Customer Booking & Live Shop Queue
  - Barber 1-Tap Ultra-Fast Workspace Stepper
  - Haircut Passport (Photos, guard sizes, beard notes)
  - Mobile POS & Split Tender Checkout
  - Production-Grade Idempotent Offline Sync (`operationId = UUID`)

### 2. Next.js Admin Web (`admin-web`)
- **Target Audience**: Business Owners, Branch Managers, Receptionists/Admins, Super Admins.
- **Form Factors**: Desktop Web / Tablet Web.
- **Key Modules**:
  - **Full Enterprise Resource Planning (ERP)**
  - Financial Aggregation & Staff Economics
  - Multi-Branch & Chair Allocation Matrix
  - Automated Inventory Depletion & Procurement
  - Staff Payouts & Commission Engine
  - Super Admin Multi-Tenant Platform Console

### 3. Barber PWA (`barber-pwa`)
- **Target Audience**: Barbers (Emergency Fallback).
- **Form Factors**: Mobile Web (PWA).
- **Key Modules**:
  - **Intentionally a lightweight subset**
  - Emergency 1-tap appointment stepper
  - Today's appointment schedule
  - IndexedDB offline mutation queue with idempotent batch replay (`/offline/operations/batch`)

---

## Development Policy

> [!NOTE]
> Do **NOT** attempt to build 1:1 feature parity across all three client applications. Each platform has a dedicated role. Flutter is the primary mobile operational tool; Next.js is the full administrative ERP; and the PWA is an intentional lightweight emergency fallback.
