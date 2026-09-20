-- Phase 2 differentiation: marketing rules, pricing promotions, demand analytics permissions

CREATE TABLE IF NOT EXISTS marketing_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    name VARCHAR(120) NOT NULL,
    rule_type VARCHAR(40) NOT NULL DEFAULT 'REBOOKING_REMINDER',
    target_segment VARCHAR(40) NOT NULL DEFAULT 'INACTIVE',
    channel VARCHAR(20) NOT NULL DEFAULT 'SMS',
    message_template TEXT NOT NULL,
    days_threshold INT NOT NULL DEFAULT 21,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_marketing_rules_org ON marketing_rules(organization_id);

CREATE TABLE IF NOT EXISTS pricing_rules (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    name VARCHAR(120) NOT NULL,
    rule_type VARCHAR(40) NOT NULL,
    amount_etb NUMERIC(12, 2) NOT NULL DEFAULT 0,
    amount_type VARCHAR(20) NOT NULL DEFAULT 'FIXED',
    min_barber_rating NUMERIC(3, 2),
    applies_weekend BOOLEAN NOT NULL DEFAULT FALSE,
    hour_start INT,
    hour_end INT,
    starts_at TIMESTAMP WITH TIME ZONE,
    ends_at TIMESTAMP WITH TIME ZONE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    priority INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_pricing_rules_org ON pricing_rules(organization_id);

INSERT INTO erp_permissions (code, module, label, description) VALUES
('marketing.view', 'marketing', 'View marketing', 'View marketing automation rules and logs'),
('marketing.manage', 'marketing', 'Manage marketing', 'Create and edit marketing automation rules'),
('pricing.view', 'pricing', 'View pricing', 'View dynamic pricing and promotions'),
('pricing.manage', 'pricing', 'Manage pricing', 'Create and edit pricing promotions'),
('demand.view', 'analytics', 'View demand', 'View demand forecast and occupancy heatmaps')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES
    ('marketing.view'), ('marketing.manage'),
    ('pricing.view'), ('pricing.manage'),
    ('demand.view')
) AS p(code)
WHERE r.code IN ('OWNER', 'ADMIN') AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

-- Seed default rebooking rule for existing orgs
INSERT INTO marketing_rules (organization_id, name, rule_type, target_segment, channel, message_template, days_threshold, is_active)
SELECT o.id,
       'Rebooking reminder',
       'REBOOKING_REMINDER',
       'INACTIVE',
       'SMS',
       'Hi {name}! It''s been a while — book your next cut before slots fill up.',
       21,
       TRUE
FROM organizations o
WHERE NOT EXISTS (
    SELECT 1 FROM marketing_rules mr WHERE mr.organization_id = o.id AND mr.rule_type = 'REBOOKING_REMINDER'
);

-- Seed default weekend + VIP pricing rules for existing orgs
INSERT INTO pricing_rules (organization_id, name, rule_type, amount_etb, amount_type, applies_weekend, is_active, priority)
SELECT o.id, 'Weekend peak', 'WEEKEND_PEAK', 50, 'FIXED', TRUE, TRUE, 10
FROM organizations o
WHERE NOT EXISTS (
    SELECT 1 FROM pricing_rules pr WHERE pr.organization_id = o.id AND pr.rule_type = 'WEEKEND_PEAK'
);

INSERT INTO pricing_rules (organization_id, name, rule_type, amount_etb, amount_type, min_barber_rating, is_active, priority)
SELECT o.id, 'VIP barber premium', 'VIP_BARBER', 100, 'FIXED', 4.90, TRUE, 20
FROM organizations o
WHERE NOT EXISTS (
    SELECT 1 FROM pricing_rules pr WHERE pr.organization_id = o.id AND pr.rule_type = 'VIP_BARBER'
);
