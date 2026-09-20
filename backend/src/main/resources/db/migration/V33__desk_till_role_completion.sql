-- Desk/till role completion: CRM for reception, payment verify for managers, inventory demo

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, 'crm.view'
FROM erp_roles r
WHERE r.code = 'RECEPTIONIST' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES
    ('payments.verify'),
    ('notifications.send'),
    ('pos.checkout'),
    ('pos.drawer')
) AS p(code)
WHERE r.code = 'BRANCH_MANAGER' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

-- Demo inventory manager (password hashed at runtime by DemoAuthSeeder)
INSERT INTO users (id, organization_id, branch_id, email, password_hash, role, is_active)
VALUES (
    '88888888-8888-8888-8888-999999999999',
    '11111111-1111-1111-1111-111111111111',
    '22222222-2222-2222-2222-222222222222',
    'inventory@kemekem.et',
    'not-hashed-demo',
    'INVENTORY_MANAGER',
    TRUE
)
ON CONFLICT (id) DO NOTHING;
