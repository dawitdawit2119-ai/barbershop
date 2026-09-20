-- Grant POS permissions to ops roles that run the till (not only CASHIER).
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES
    ('pos.checkout'),
    ('pos.drawer')
) AS p(code)
WHERE r.code IN ('OWNER', 'ADMIN', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER')
  AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
