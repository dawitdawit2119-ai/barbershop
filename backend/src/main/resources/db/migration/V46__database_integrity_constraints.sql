-- V46: Database Integrity Constraints (Uniqueness, Foreign Keys & Invariants)

-- 1. Organizations: unique slug
ALTER TABLE organizations ADD COLUMN IF NOT EXISTS slug VARCHAR(100);

UPDATE organizations
SET slug = LOWER(REGEXP_REPLACE(name, '[^a-zA-Z0-9]+', '-', 'g'))
WHERE slug IS NULL OR trim(slug) = '';

CREATE UNIQUE INDEX IF NOT EXISTS uq_organizations_slug ON organizations (slug);

-- 2. Branches: unique code per organization
ALTER TABLE branches ADD COLUMN IF NOT EXISTS code VARCHAR(50);

UPDATE branches
SET code = LOWER(REGEXP_REPLACE(COALESCE(area, name), '[^a-zA-Z0-9]+', '-', 'g'))
WHERE code IS NULL OR trim(code) = '';

CREATE UNIQUE INDEX IF NOT EXISTS uq_branches_org_code ON branches (organization_id, code);

-- 3. Unique Barber & Chair Assignments (where ends_at IS NULL)
CREATE UNIQUE INDEX IF NOT EXISTS uq_barber_active_chair
    ON chair_assignments (barber_id)
    WHERE ends_at IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_chair_active_barber
    ON chair_assignments (chair_id)
    WHERE ends_at IS NULL;

-- 4. Unique External Payment Transactions & Submissions
CREATE UNIQUE INDEX IF NOT EXISTS uq_manual_payment_tx_ref ON manual_payment_submissions (transaction_reference);

CREATE UNIQUE INDEX IF NOT EXISTS uq_subscription_invoices_chapa_ref
    ON subscription_invoices (chapa_tx_ref)
    WHERE chapa_tx_ref IS NOT NULL;

-- 5. Unique Passport / Haircut History per Appointment
CREATE UNIQUE INDEX IF NOT EXISTS uq_haircut_history_appointment ON customer_haircut_history (appointment_id);

-- 6. Unique Memberships & Loyalty Accounts
CREATE UNIQUE INDEX IF NOT EXISTS uq_customer_active_membership
    ON customer_memberships (customer_id)
    WHERE status = 'ACTIVE';

CREATE UNIQUE INDEX IF NOT EXISTS uq_loyalty_customer_barber ON loyalty_accounts (customer_id, barber_id);

-- 7. Unique Service Consumable Mapping
CREATE UNIQUE INDEX IF NOT EXISTS uq_service_consumables_mapping ON service_consumables (service_id, inventory_item_id);

-- Safe Check Constraints Block
DO $$
BEGIN
    ALTER TABLE organizations DROP CONSTRAINT IF EXISTS chk_organizations_slug_not_empty;
    ALTER TABLE organizations ADD CONSTRAINT chk_organizations_slug_not_empty CHECK (length(trim(slug)) > 0);

    ALTER TABLE branches DROP CONSTRAINT IF EXISTS chk_branches_code_not_empty;
    ALTER TABLE branches ADD CONSTRAINT chk_branches_code_not_empty CHECK (length(trim(code)) > 0);

    ALTER TABLE services DROP CONSTRAINT IF EXISTS chk_services_duration;
    ALTER TABLE services ADD CONSTRAINT chk_services_duration CHECK (duration_minutes > 0);

    ALTER TABLE services DROP CONSTRAINT IF EXISTS chk_services_price;
    ALTER TABLE services ADD CONSTRAINT chk_services_price CHECK (price_etb >= 0.00);

    ALTER TABLE appointments DROP CONSTRAINT IF EXISTS chk_appointments_times;
    ALTER TABLE appointments ADD CONSTRAINT chk_appointments_times CHECK (start_time < end_time);

    ALTER TABLE appointments DROP CONSTRAINT IF EXISTS chk_appointments_deposit;
    ALTER TABLE appointments ADD CONSTRAINT chk_appointments_deposit CHECK (deposit_etb >= 0.00);

    ALTER TABLE inventory_items DROP CONSTRAINT IF EXISTS chk_inventory_qty;
    ALTER TABLE inventory_items ADD CONSTRAINT chk_inventory_qty CHECK (quantity >= 0);

    ALTER TABLE inventory_items DROP CONSTRAINT IF EXISTS chk_inventory_min;
    ALTER TABLE inventory_items ADD CONSTRAINT chk_inventory_min CHECK (min_threshold >= 0);

    ALTER TABLE inventory_items DROP CONSTRAINT IF EXISTS chk_inventory_price;
    ALTER TABLE inventory_items ADD CONSTRAINT chk_inventory_price CHECK (price_etb >= 0.00);

    ALTER TABLE pos_orders DROP CONSTRAINT IF EXISTS chk_pos_subtotal;
    ALTER TABLE pos_orders ADD CONSTRAINT chk_pos_subtotal CHECK (subtotal_etb >= 0.00);

    ALTER TABLE pos_orders DROP CONSTRAINT IF EXISTS chk_pos_discount;
    ALTER TABLE pos_orders ADD CONSTRAINT chk_pos_discount CHECK (discount_etb >= 0.00);

    ALTER TABLE pos_orders DROP CONSTRAINT IF EXISTS chk_pos_total;
    ALTER TABLE pos_orders ADD CONSTRAINT chk_pos_total CHECK (total_etb >= 0.00);

    ALTER TABLE payment_transactions DROP CONSTRAINT IF EXISTS chk_payments_amount;
    ALTER TABLE payment_transactions ADD CONSTRAINT chk_payments_amount CHECK (amount_etb > 0.00);

    ALTER TABLE memberships DROP CONSTRAINT IF EXISTS chk_memberships_price;
    ALTER TABLE memberships ADD CONSTRAINT chk_memberships_price CHECK (monthly_price_etb >= 0.00);

    ALTER TABLE memberships DROP CONSTRAINT IF EXISTS chk_memberships_haircuts;
    ALTER TABLE memberships ADD CONSTRAINT chk_memberships_haircuts CHECK (haircuts_allowed >= 0);

    ALTER TABLE memberships DROP CONSTRAINT IF EXISTS chk_memberships_beards;
    ALTER TABLE memberships ADD CONSTRAINT chk_memberships_beards CHECK (beard_trims_allowed >= 0);

    ALTER TABLE customer_memberships DROP CONSTRAINT IF EXISTS chk_cust_mem_haircuts;
    ALTER TABLE customer_memberships ADD CONSTRAINT chk_cust_mem_haircuts CHECK (remaining_haircuts >= 0);

    ALTER TABLE customer_memberships DROP CONSTRAINT IF EXISTS chk_cust_mem_beards;
    ALTER TABLE customer_memberships ADD CONSTRAINT chk_cust_mem_beards CHECK (remaining_beard_trims >= 0);

    ALTER TABLE barbers DROP CONSTRAINT IF EXISTS chk_barber_commission;
    ALTER TABLE barbers ADD CONSTRAINT chk_barber_commission CHECK (commission_rate >= 0.00 AND commission_rate <= 100.00);

    ALTER TABLE barbers DROP CONSTRAINT IF EXISTS chk_barber_salary;
    ALTER TABLE barbers ADD CONSTRAINT chk_barber_salary CHECK (monthly_salary >= 0.00);

    ALTER TABLE barbers DROP CONSTRAINT IF EXISTS chk_barber_rent;
    ALTER TABLE barbers ADD CONSTRAINT chk_barber_rent CHECK (chair_rent_weekly >= 0.00);

    ALTER TABLE service_consumables DROP CONSTRAINT IF EXISTS chk_service_consumables_qty;
    ALTER TABLE service_consumables ADD CONSTRAINT chk_service_consumables_qty CHECK (quantity_used > 0);
END $$;
