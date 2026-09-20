-- P0: production hardening — auth, POS, booking availability, audit permissions

ALTER TABLE users ADD COLUMN IF NOT EXISTS refresh_token_expires_at TIMESTAMPTZ;

ALTER TABLE pos_orders ADD COLUMN IF NOT EXISTS tip_etb NUMERIC(10, 2) NOT NULL DEFAULT 0.00;

ALTER TABLE walkin_queue ADD COLUMN IF NOT EXISTS service_duration_minutes INT NOT NULL DEFAULT 25;

-- Branch-wide closures (holidays)
CREATE TABLE branch_holidays (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    branch_id UUID NOT NULL REFERENCES branches(id) ON DELETE CASCADE,
    holiday_date DATE NOT NULL,
    name VARCHAR(255),
    UNIQUE (branch_id, holiday_date)
);

CREATE INDEX idx_branch_holidays_lookup ON branch_holidays (branch_id, holiday_date);

-- Recurring breaks within a barber's working day (e.g. lunch)
CREATE TABLE barber_schedule_breaks (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    day_of_week INT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    label VARCHAR(100)
);

CREATE INDEX idx_barber_breaks_lookup ON barber_schedule_breaks (barber_id, day_of_week);

-- One-off leave / sick days
CREATE TABLE barber_time_off (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    reason VARCHAR(255),
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_barber_time_off_lookup ON barber_time_off (barber_id, start_date, end_date);

-- Audit log read permission
INSERT INTO erp_permissions (code, module, label, description) VALUES
('audit.view', 'audit', 'View audit logs', 'View system audit trail')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, 'audit.view'
FROM erp_roles r
WHERE r.code IN ('OWNER', 'ADMIN') AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
