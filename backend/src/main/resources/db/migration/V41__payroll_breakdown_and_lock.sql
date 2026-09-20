-- Payroll line breakdowns, adjustments, and paid lock timestamps

ALTER TABLE payroll_runs
    ADD COLUMN IF NOT EXISTS approved_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS paid_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS locked_at TIMESTAMPTZ;

ALTER TABLE payroll_run_lines
    ADD COLUMN IF NOT EXISTS compensation_type VARCHAR(32),
    ADD COLUMN IF NOT EXISTS revenue_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS commission_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS salary_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS chair_rent_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS adjustment_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS shop_share_etb NUMERIC(12, 2) NOT NULL DEFAULT 0;

-- Backfill compensation type from legacy notes when it looks like a known type
UPDATE payroll_run_lines
SET compensation_type = notes
WHERE compensation_type IS NULL
  AND notes IN ('COMMISSION', 'FIXED_SALARY', 'CHAIR_RENTAL', 'HYBRID');
