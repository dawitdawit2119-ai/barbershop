-- V46: Database Integrity Constraints (Uniqueness, Foreign Keys & Invariants)

-- 1. Organizations: unique slug
ALTER TABLE organizations ADD COLUMN IF NOT EXISTS slug VARCHAR(100);

UPDATE organizations
SET slug = LOWER(REGEXP_REPLACE(name, '[^a-zA-Z0-9]+', '-', 'g'))
WHERE slug IS NULL OR trim(slug) = '';

ALTER TABLE organizations
    ADD CONSTRAINT uq_organizations_slug UNIQUE (slug),
    ADD CONSTRAINT chk_organizations_slug_not_empty CHECK (length(trim(slug)) > 0);

-- 2. Branches: unique code per organization
ALTER TABLE branches ADD COLUMN IF NOT EXISTS code VARCHAR(50);

UPDATE branches
SET code = LOWER(REGEXP_REPLACE(COALESCE(area, name), '[^a-zA-Z0-9]+', '-', 'g'))
WHERE code IS NULL OR trim(code) = '';

ALTER TABLE branches
    ADD CONSTRAINT uq_branches_org_code UNIQUE (organization_id, code),
    ADD CONSTRAINT chk_branches_code_not_empty CHECK (length(trim(code)) > 0);

-- 3. Unique Barber & Chair Assignments (where ends_at IS NULL)
CREATE UNIQUE INDEX IF NOT EXISTS uq_barber_active_chair
    ON chair_assignments (barber_id)
    WHERE ends_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_chair_active_barber
    ON chair_assignments (chair_id)
    WHERE ends_at IS NULL;

-- 4. Unique External Payment Transactions & Submissions
ALTER TABLE manual_payment_submissions
    ADD CONSTRAINT uq_manual_payment_tx_ref UNIQUE (transaction_reference);

CREATE UNIQUE INDEX IF NOT EXISTS uq_subscription_invoices_chapa_ref
    ON subscription_invoices (chapa_tx_ref)
    WHERE chapa_tx_ref IS NOT NULL;

-- 5. Unique Passport / Haircut History per Appointment
ALTER TABLE customer_haircut_history
    ADD CONSTRAINT uq_haircut_history_appointment UNIQUE (appointment_id);

-- 6. Unique Memberships & Loyalty Accounts
CREATE UNIQUE INDEX IF NOT EXISTS uq_customer_active_membership
    ON customer_memberships (customer_id)
    WHERE status = 'ACTIVE';

ALTER TABLE loyalty_accounts
    ADD CONSTRAINT uq_loyalty_customer_barber UNIQUE (customer_id, barber_id);

-- 7. Unique Service Consumable Mapping
ALTER TABLE service_consumables
    ADD CONSTRAINT uq_service_consumables_mapping UNIQUE (service_id, inventory_item_id);

-- 8. Financial, Scheduling & Business Invariant Check Constraints
ALTER TABLE services
    ADD CONSTRAINT chk_services_duration CHECK (duration_minutes > 0),
    ADD CONSTRAINT chk_services_price CHECK (price_etb >= 0.00);

ALTER TABLE appointments
    ADD CONSTRAINT chk_appointments_times CHECK (start_time < end_time),
    ADD CONSTRAINT chk_appointments_deposit CHECK (deposit_etb >= 0.00);

ALTER TABLE inventory_items
    ADD CONSTRAINT chk_inventory_qty CHECK (quantity >= 0),
    ADD CONSTRAINT chk_inventory_min CHECK (min_threshold >= 0),
    ADD CONSTRAINT chk_inventory_price CHECK (price_etb >= 0.00);

ALTER TABLE pos_orders
    ADD CONSTRAINT chk_pos_subtotal CHECK (subtotal_etb >= 0.00),
    ADD CONSTRAINT chk_pos_discount CHECK (discount_etb >= 0.00),
    ADD CONSTRAINT chk_pos_total CHECK (total_etb >= 0.00);

ALTER TABLE payment_transactions
    ADD CONSTRAINT chk_payments_amount CHECK (amount_etb > 0.00);

ALTER TABLE memberships
    ADD CONSTRAINT chk_memberships_price CHECK (monthly_price_etb >= 0.00),
    ADD CONSTRAINT chk_memberships_haircuts CHECK (haircuts_allowed >= 0),
    ADD CONSTRAINT chk_memberships_beards CHECK (beard_trims_allowed >= 0);

ALTER TABLE customer_memberships
    ADD CONSTRAINT chk_cust_mem_haircuts CHECK (remaining_haircuts >= 0),
    ADD CONSTRAINT chk_cust_mem_beards CHECK (remaining_beard_trims >= 0);

ALTER TABLE barbers
    ADD CONSTRAINT chk_barber_commission CHECK (commission_rate >= 0.00 AND commission_rate <= 100.00),
    ADD CONSTRAINT chk_barber_salary CHECK (monthly_salary >= 0.00),
    ADD CONSTRAINT chk_barber_rent CHECK (chair_rent_weekly >= 0.00);

ALTER TABLE service_consumables
    ADD CONSTRAINT chk_service_consumables_qty CHECK (quantity_used > 0);
