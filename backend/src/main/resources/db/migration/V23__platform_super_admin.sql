-- Platform super admin for cross-tenant management

INSERT INTO erp_permissions (code, module, label, description) VALUES
('platform.tenants.view', 'platform', 'View tenants', 'List and inspect all organizations'),
('platform.tenants.manage', 'platform', 'Manage tenants', 'Suspend, activate, and configure tenant subscriptions')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_roles (id, organization_id, code, name, description, is_system) VALUES
('aaaaaaaa-aaaa-aaaa-aaaa-000000000099', NULL, 'SUPER_ADMIN', 'Platform Super Admin', 'Manage all barbershop tenants on the platform', TRUE)
ON CONFLICT DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES ('platform.tenants.view'), ('platform.tenants.manage')) AS p(code)
WHERE r.code = 'SUPER_ADMIN' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;

INSERT INTO users (id, organization_id, branch_id, email, password_hash, role, is_active, display_name)
VALUES (
    '99999999-9999-9999-9999-111111111111',
    NULL,
    NULL,
    'superadmin@barbershop.et',
    'PENDING_HASH',
    'SUPER_ADMIN',
    TRUE,
    'Platform Super Admin'
)
ON CONFLICT (email) DO UPDATE SET role = 'SUPER_ADMIN', organization_id = NULL, branch_id = NULL, is_active = TRUE;
