-- Chair-side Leul Verifier: barbers can approve/reject manual Telebirr/CBE deposits.
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN (VALUES
    ('payments.verify'),
    ('payments.view')
) AS p(code)
WHERE r.code = 'BARBER' AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
