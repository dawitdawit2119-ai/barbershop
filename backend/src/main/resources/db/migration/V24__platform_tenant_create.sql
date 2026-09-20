-- Platform tenant provisioning permission

INSERT INTO erp_permissions (code, module, label, description) VALUES
('platform.tenants.create', 'platform', 'Create tenants', 'Provision new organizations from the platform console')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, 'platform.tenants.create'
FROM erp_roles r
WHERE r.code = 'SUPER_ADMIN' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
