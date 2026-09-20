-- Complete staff/cashier ops: permissions, demo cashier, notifications.send

INSERT INTO erp_permissions (code, module, label, description) VALUES
('notifications.send', 'notifications', 'Send notifications', 'Send staff-initiated customer messages'),
('pos.checkout', 'pos', 'POS checkout', 'Process point-of-sale checkouts'),
('pos.drawer', 'pos', 'Cash drawer', 'Open and close cash drawers')
ON CONFLICT (code) DO NOTHING;

-- Expand CASHIER capabilities for front desk + POS day ops
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES
    ('queue.manage'),
    ('payments.verify'),
    ('crm.view'),
    ('pos.checkout'),
    ('pos.drawer'),
    ('live.view')
) AS p(code)
WHERE r.code = 'CASHIER' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, 'notifications.send'
FROM erp_roles r
WHERE r.code IN ('OWNER', 'ADMIN', 'RECEPTIONIST', 'BRANCH_MANAGER') AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

-- Demo cashier user (password hashed at runtime by DemoAuthSeeder)
INSERT INTO users (id, organization_id, branch_id, email, password_hash, role, is_active)
VALUES (
    '88888888-8888-8888-8888-666666666666',
    '11111111-1111-1111-1111-111111111111',
    '22222222-2222-2222-2222-222222222222',
    'cashier@kemekem.et',
    'not-hashed-demo',
    'CASHIER',
    TRUE
)
ON CONFLICT (id) DO NOTHING;
