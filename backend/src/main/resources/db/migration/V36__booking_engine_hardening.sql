-- P0: Booking engine hardening — DB invariants beyond Java checks

-- Locked price at confirm + unpaid deposit hold expiry
ALTER TABLE appointments
    ADD COLUMN IF NOT EXISTS quoted_price_etb NUMERIC(10, 2),
    ADD COLUMN IF NOT EXISTS duration_minutes INT,
    ADD COLUMN IF NOT EXISTS hold_expires_at TIMESTAMPTZ;

-- Backfill snapshots from related service where missing
UPDATE appointments a
SET quoted_price_etb = COALESCE(a.quoted_price_etb, s.price_etb),
    duration_minutes = COALESCE(a.duration_minutes, s.duration_minutes)
FROM services s
WHERE s.id = a.service_id
  AND (a.quoted_price_etb IS NULL OR a.duration_minutes IS NULL);

-- Existing unpaid holds get a short expiry so the constraint can be applied
UPDATE appointments
SET hold_expires_at = COALESCE(hold_expires_at, created_at + INTERVAL '15 minutes', NOW() + INTERVAL '15 minutes')
WHERE status = 'PENDING_PAYMENT'
  AND hold_expires_at IS NULL;

-- Confirmed / terminal rows must not keep a hold timer
UPDATE appointments
SET hold_expires_at = NULL
WHERE status <> 'PENDING_PAYMENT'
  AND hold_expires_at IS NOT NULL;

ALTER TABLE appointments
    ALTER COLUMN quoted_price_etb SET DEFAULT 0,
    ALTER COLUMN duration_minutes SET DEFAULT 30;

-- End must be after start (invariant)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'appointments_end_after_start'
    ) THEN
        ALTER TABLE appointments
            ADD CONSTRAINT appointments_end_after_start
            CHECK (end_time > start_time);
    END IF;
END $$;

-- Status vocabulary (includes payment hold lifecycle)
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'appointments_status_known'
    ) THEN
        ALTER TABLE appointments
            ADD CONSTRAINT appointments_status_known
            CHECK (status IN (
                'PENDING_PAYMENT',
                'BOOKED',
                'ARRIVED',
                'IN_SERVICE',
                'COMPLETED',
                'CANCELLED',
                'NO_SHOW',
                'PAYMENT_REJECTED'
            ));
    END IF;
END $$;

-- Unpaid holds must expire; confirmed bookings must not hold a deposit timer
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'appointments_hold_expiry_consistent'
    ) THEN
        ALTER TABLE appointments
            ADD CONSTRAINT appointments_hold_expiry_consistent
            CHECK (
                (status = 'PENDING_PAYMENT' AND hold_expires_at IS NOT NULL)
                OR (status <> 'PENDING_PAYMENT' AND hold_expires_at IS NULL)
                OR status IN ('CANCELLED', 'NO_SHOW', 'PAYMENT_REJECTED')
            );
    END IF;
END $$;

-- Lookups for conflict scans and hold expiry
CREATE INDEX IF NOT EXISTS idx_appointments_barber_active_range
    ON appointments (barber_id, start_time, end_time)
    WHERE status NOT IN ('CANCELLED', 'NO_SHOW', 'PAYMENT_REJECTED');

CREATE INDEX IF NOT EXISTS idx_appointments_pending_hold_expiry
    ON appointments (hold_expires_at)
    WHERE status = 'PENDING_PAYMENT' AND hold_expires_at IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_appointments_branch_start
    ON appointments (branch_id, start_time)
    WHERE status NOT IN ('CANCELLED', 'NO_SHOW', 'PAYMENT_REJECTED');

-- Free the calendar for payment-rejected rows (same as cancel / no-show)
ALTER TABLE appointments DROP CONSTRAINT IF EXISTS appointments_no_barber_overlap;
ALTER TABLE appointments
    ADD CONSTRAINT appointments_no_barber_overlap
    EXCLUDE USING gist (
        barber_id WITH =,
        tstzrange(start_time, end_time, '[)') WITH &&
    )
    WHERE (status NOT IN ('CANCELLED', 'NO_SHOW', 'PAYMENT_REJECTED'));
