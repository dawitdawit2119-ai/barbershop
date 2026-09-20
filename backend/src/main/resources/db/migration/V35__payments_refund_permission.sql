-- Formalize payment refund capability as an ERP permission.
-- Mirrors PaymentController @PreAuthorize roles for refund.

INSERT INTO erp_permissions (code, module, label, description) VALUES
('payments.refund', 'payments', 'Refund payments', 'Issue refunds for successful payment transactions')
ON CONFLICT (code) DO NOTHING;

INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, 'payments.refund'
FROM erp_roles r
WHERE r.code IN ('OWNER', 'ADMIN', 'RECEPTIONIST', 'BRANCH_MANAGER')
  AND r.organization_id IS NULL
ON CONFLICT DO NOTHING;
