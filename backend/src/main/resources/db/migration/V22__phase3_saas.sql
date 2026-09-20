-- Phase 3: SaaS subscriptions, billing, feature limits, marketplace opt-in

ALTER TABLE subscription_plans ADD COLUMN IF NOT EXISTS max_customers INT NOT NULL DEFAULT 500;
ALTER TABLE subscription_plans ADD COLUMN IF NOT EXISTS feature_pos BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE subscription_plans ADD COLUMN IF NOT EXISTS feature_inventory BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE subscription_plans ADD COLUMN IF NOT EXISTS feature_ai BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE subscription_plans ADD COLUMN IF NOT EXISTS feature_analytics BOOLEAN NOT NULL DEFAULT FALSE;

UPDATE subscription_plans SET
    max_customers = 500,
    feature_pos = FALSE,
    feature_inventory = FALSE,
    feature_ai = FALSE,
    feature_analytics = FALSE
WHERE name = 'STARTER';

UPDATE subscription_plans SET
    max_customers = 5000,
    feature_pos = TRUE,
    feature_inventory = TRUE,
    feature_ai = FALSE,
    feature_analytics = TRUE
WHERE name = 'BUSINESS';

UPDATE subscription_plans SET
    max_customers = 999999,
    feature_pos = TRUE,
    feature_inventory = TRUE,
    feature_ai = TRUE,
    feature_analytics = TRUE
WHERE name = 'ENTERPRISE';

CREATE TABLE organization_subscriptions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL UNIQUE REFERENCES organizations(id) ON DELETE CASCADE,
    plan_id UUID NOT NULL REFERENCES subscription_plans(id),
    status VARCHAR(30) NOT NULL DEFAULT 'TRIAL',
    trial_ends_at TIMESTAMPTZ,
    current_period_start TIMESTAMPTZ,
    current_period_end TIMESTAMPTZ,
    grace_ends_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE subscription_invoices (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    plan_id UUID NOT NULL REFERENCES subscription_plans(id),
    amount_etb NUMERIC(10, 2) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    chapa_tx_ref VARCHAR(120),
    paid_at TIMESTAMPTZ,
    period_start TIMESTAMPTZ,
    period_end TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_subscription_invoices_org ON subscription_invoices (organization_id, created_at DESC);

ALTER TABLE branches ADD COLUMN IF NOT EXISTS list_on_marketplace BOOLEAN NOT NULL DEFAULT TRUE;

-- Demo org: active ENTERPRISE subscription
INSERT INTO organization_subscriptions (organization_id, plan_id, status, current_period_start, current_period_end)
SELECT '11111111-1111-1111-1111-111111111111', id, 'ACTIVE', CURRENT_TIMESTAMP, CURRENT_TIMESTAMP + INTERVAL '30 days'
FROM subscription_plans WHERE name = 'ENTERPRISE'
ON CONFLICT (organization_id) DO NOTHING;

INSERT INTO erp_permissions (code, module, label, description) VALUES
('billing.view', 'billing', 'View billing', 'Subscription plan and invoices'),
('billing.manage', 'billing', 'Manage billing', 'Upgrade plan and pay invoices')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES ('billing.view'), ('billing.manage')) AS p(code)
WHERE r.code IN ('OWNER', 'ADMIN') AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
