-- P0: POS financial correctness — one completion, one set of side effects

ALTER TABLE pos_orders
    ADD COLUMN IF NOT EXISTS appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_pos_orders_appointment
    ON pos_orders (appointment_id)
    WHERE appointment_id IS NOT NULL;

-- One haircut passport row per completed appointment
CREATE UNIQUE INDEX IF NOT EXISTS uq_haircut_history_appointment
    ON customer_haircut_history (appointment_id)
    WHERE appointment_id IS NOT NULL;

-- One loyalty account per customer+barber
CREATE UNIQUE INDEX IF NOT EXISTS uq_loyalty_accounts_customer_barber
    ON loyalty_accounts (customer_id, barber_id);

CREATE TABLE IF NOT EXISTS loyalty_ledger (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID NOT NULL REFERENCES appointments(id) ON DELETE CASCADE,
    customer_id UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    entry_type VARCHAR(20) NOT NULL,
    points INT NOT NULL,
    amount_etb NUMERIC(10, 2),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT loyalty_ledger_entry_type_known CHECK (entry_type IN ('REDEEM', 'ACCRUE')),
    CONSTRAINT uq_loyalty_ledger_appointment_type UNIQUE (appointment_id, entry_type)
);

CREATE TABLE IF NOT EXISTS commission_entries (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID NOT NULL UNIQUE REFERENCES appointments(id) ON DELETE CASCADE,
    pos_order_id UUID NOT NULL REFERENCES pos_orders(id) ON DELETE CASCADE,
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    order_total_etb NUMERIC(10, 2) NOT NULL,
    commission_rate NUMERIC(8, 4) NOT NULL,
    commission_etb NUMERIC(10, 2) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Idempotent completion snapshot for safe client retries
CREATE TABLE IF NOT EXISTS service_completions (
    appointment_id UUID PRIMARY KEY REFERENCES appointments(id) ON DELETE CASCADE,
    pos_order_id UUID NOT NULL REFERENCES pos_orders(id),
    haircut_history_id UUID REFERENCES customer_haircut_history(id),
    commission_etb NUMERIC(10, 2) NOT NULL DEFAULT 0,
    subtotal_etb NUMERIC(10, 2) NOT NULL,
    discount_etb NUMERIC(10, 2) NOT NULL DEFAULT 0,
    tip_etb NUMERIC(10, 2) NOT NULL DEFAULT 0,
    total_etb NUMERIC(10, 2) NOT NULL,
    payment_method VARCHAR(50) NOT NULL,
    loyalty_points_earned INT NOT NULL DEFAULT 0,
    loyalty_points_redeemed INT NOT NULL DEFAULT 0,
    loyalty_discount_etb NUMERIC(10, 2) NOT NULL DEFAULT 0,
    loyalty_balance INT,
    loyalty_tier VARCHAR(50),
    membership_credit_applied BOOLEAN NOT NULL DEFAULT FALSE,
    membership_credit_type VARCHAR(50),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
