-- Payroll runs + line items

CREATE TABLE IF NOT EXISTS payroll_runs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    branch_id UUID NOT NULL REFERENCES branches(id) ON DELETE CASCADE,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'DRAFT',
    total_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_payroll_runs_status CHECK (status IN ('DRAFT', 'APPROVED', 'PAID'))
);

CREATE INDEX IF NOT EXISTS idx_payroll_runs_branch ON payroll_runs (branch_id);
CREATE INDEX IF NOT EXISTS idx_payroll_runs_org ON payroll_runs (organization_id);

CREATE TABLE IF NOT EXISTS payroll_run_lines (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    run_id UUID NOT NULL REFERENCES payroll_runs(id) ON DELETE CASCADE,
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    amount_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    notes TEXT
);

CREATE INDEX IF NOT EXISTS idx_payroll_run_lines_run ON payroll_run_lines (run_id);
