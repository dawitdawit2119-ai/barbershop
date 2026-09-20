-- First-class chairs/shifts, accounting expenses/tax filings, passport prefs, platform support

-- Chairs
CREATE TABLE IF NOT EXISTS chairs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    branch_id UUID NOT NULL REFERENCES branches(id) ON DELETE CASCADE,
    label VARCHAR(60) NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    status VARCHAR(30) NOT NULL DEFAULT 'AVAILABLE',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_chairs_branch ON chairs(branch_id);

CREATE TABLE IF NOT EXISTS chair_assignments (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    chair_id UUID NOT NULL REFERENCES chairs(id) ON DELETE CASCADE,
    barber_id UUID NOT NULL REFERENCES barbers(id) ON DELETE CASCADE,
    starts_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ends_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_chair_assignments_chair ON chair_assignments(chair_id);
CREATE INDEX IF NOT EXISTS idx_chair_assignments_active ON chair_assignments(chair_id) WHERE ends_at IS NULL;

CREATE TABLE IF NOT EXISTS shift_templates (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    branch_id UUID NOT NULL REFERENCES branches(id) ON DELETE CASCADE,
    name VARCHAR(120) NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    days_mask INT NOT NULL DEFAULT 62,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_shift_templates_branch ON shift_templates(branch_id);

-- Backfill chairs from chairs_count
INSERT INTO chairs (branch_id, label, sort_order, is_active, status)
SELECT b.id, 'Chair ' || g.n, g.n, TRUE, 'AVAILABLE'
FROM branches b
CROSS JOIN LATERAL generate_series(1, GREATEST(COALESCE(b.chairs_count, 1), 1)) AS g(n)
WHERE NOT EXISTS (SELECT 1 FROM chairs c WHERE c.branch_id = b.id);

-- Default morning/evening templates per branch
INSERT INTO shift_templates (branch_id, name, start_time, end_time, days_mask, is_active)
SELECT b.id, 'Morning', TIME '08:00', TIME '14:00', 62, TRUE
FROM branches b
WHERE NOT EXISTS (SELECT 1 FROM shift_templates st WHERE st.branch_id = b.id AND st.name = 'Morning');

INSERT INTO shift_templates (branch_id, name, start_time, end_time, days_mask, is_active)
SELECT b.id, 'Evening', TIME '14:00', TIME '20:00', 62, TRUE
FROM branches b
WHERE NOT EXISTS (SELECT 1 FROM shift_templates st WHERE st.branch_id = b.id AND st.name = 'Evening');

-- Accounting
CREATE TABLE IF NOT EXISTS expenses (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
    category VARCHAR(60) NOT NULL,
    description TEXT,
    amount_etb NUMERIC(14, 2) NOT NULL,
    expense_date DATE NOT NULL,
    tax_deductible BOOLEAN NOT NULL DEFAULT TRUE,
    receipt_url TEXT,
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_expenses_org_date ON expenses(organization_id, expense_date);

CREATE TABLE IF NOT EXISTS tax_filings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    period_start DATE NOT NULL,
    period_end DATE NOT NULL,
    taxable_revenue_etb NUMERIC(14, 2) NOT NULL DEFAULT 0,
    tax_collected_etb NUMERIC(14, 2) NOT NULL DEFAULT 0,
    deductible_expenses_etb NUMERIC(14, 2) NOT NULL DEFAULT 0,
    tax_due_etb NUMERIC(14, 2) NOT NULL DEFAULT 0,
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
    filed_at TIMESTAMP WITH TIME ZONE,
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_tax_filings_org ON tax_filings(organization_id);

-- Passport preferences
ALTER TABLE customers ADD COLUMN IF NOT EXISTS face_shape VARCHAR(40);
ALTER TABLE customers ADD COLUMN IF NOT EXISTS hair_type VARCHAR(40);
ALTER TABLE customers ADD COLUMN IF NOT EXISTS preferred_style VARCHAR(120);
ALTER TABLE customers ADD COLUMN IF NOT EXISTS maintenance_level VARCHAR(40);

CREATE TABLE IF NOT EXISTS style_catalog (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    style_name VARCHAR(120) NOT NULL UNIQUE,
    description TEXT,
    face_shapes TEXT,
    hair_types TEXT,
    maintenance_level VARCHAR(40),
    keywords TEXT,
    image_url TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO style_catalog (style_name, description, face_shapes, hair_types, maintenance_level, keywords, image_url)
VALUES
('Low Fade + Textured Crop', 'Sharp sides with textured top.', 'oval,square,diamond', 'straight,wavy', 'MEDIUM', 'fade,crop,texture', NULL),
('Mid Fade + Clean Crop', 'Balanced mid fade with neat top.', 'oval,round,heart', 'straight', 'LOW', 'fade,crop,clean', NULL),
('Taper Fade + Curly Top', 'Tapered sides preserving natural curls.', 'oval,round', 'curly,coily', 'MEDIUM', 'taper,curl', NULL),
('High Fade + Quiff', 'High contrast fade with styled quiff.', 'oval,square,diamond', 'straight,wavy', 'HIGH', 'fade,quiff', NULL),
('Skin Fade + Beard Lineup', 'Skin fade with sharp beard edges.', 'square,oval', 'straight,wavy,curly', 'HIGH', 'skin,fade,beard', NULL),
('Buzz Cut + Soft Taper', 'Low-maintenance buzz with soft taper.', 'oval,round,square', 'straight,wavy,curly,coily', 'LOW', 'buzz,taper', NULL)
ON CONFLICT (style_name) DO NOTHING;

-- Platform support / impersonation
INSERT INTO erp_permissions (code, module, label, description) VALUES
('chairs.view', 'operations', 'View chairs', 'View chair inventory and utilization'),
('chairs.manage', 'operations', 'Manage chairs', 'Manage chairs, assignments, and shift templates'),
('expenses.view', 'finance', 'View expenses', 'View organization expenses'),
('expenses.manage', 'finance', 'Manage expenses', 'Create and edit expenses and tax filings'),
('platform.tenants.impersonate', 'platform', 'Impersonate tenant', 'Start support sessions as a tenant user')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES
    ('chairs.view'), ('chairs.manage'),
    ('expenses.view'), ('expenses.manage')
) AS p(code)
WHERE r.code IN ('OWNER', 'ADMIN') AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES ('expenses.view'), ('chairs.view')) AS p(code)
WHERE r.code = 'MANAGER' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, 'platform.tenants.impersonate'
FROM erp_roles r
WHERE r.code = 'SUPER_ADMIN' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
