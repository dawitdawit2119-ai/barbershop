-- Phase 1: CRM, financial reporting, review moderation, org settings

ALTER TABLE reviews ADD COLUMN IF NOT EXISTS status VARCHAR(20) NOT NULL DEFAULT 'PENDING';
ALTER TABLE reviews ADD COLUMN IF NOT EXISTS moderated_at TIMESTAMPTZ;
ALTER TABLE reviews ADD COLUMN IF NOT EXISTS moderated_by UUID REFERENCES users(id);

UPDATE reviews SET status = 'APPROVED' WHERE status = 'PENDING';

ALTER TABLE customers ADD COLUMN IF NOT EXISTS last_visit_at TIMESTAMPTZ;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS cancellation_count INT NOT NULL DEFAULT 0;
ALTER TABLE customers ADD COLUMN IF NOT EXISTS no_show_count INT NOT NULL DEFAULT 0;

CREATE TABLE organization_settings (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID NOT NULL REFERENCES organizations(id) ON DELETE CASCADE,
    setting_key VARCHAR(80) NOT NULL,
    setting_value TEXT NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (organization_id, setting_key)
);

CREATE INDEX idx_org_settings_lookup ON organization_settings (organization_id);

INSERT INTO erp_permissions (code, module, label, description) VALUES
('crm.view', 'crm', 'View CRM', 'Customer profiles and segments'),
('finance.view', 'finance', 'View financial reports', 'Revenue and branch P&L'),
('settings.manage', 'settings', 'Manage settings', 'Organization configuration'),
('reviews.moderate', 'engagement', 'Moderate reviews', 'Approve or hide customer reviews'),
('audit.view', 'audit', 'View audit logs', 'View system audit trail')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES ('crm.view'), ('finance.view'), ('settings.manage'), ('reviews.moderate'), ('audit.view')) AS p(code)
WHERE r.code IN ('OWNER', 'ADMIN') AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
JOIN (VALUES ('crm.view'), ('finance.view')) AS p(code) ON TRUE
WHERE r.code = 'BRANCH_MANAGER' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
