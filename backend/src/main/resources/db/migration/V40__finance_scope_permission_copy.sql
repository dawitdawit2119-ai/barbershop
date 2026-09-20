-- Clarify finance permission wording: internal tax records, not government e-filing.

UPDATE erp_permissions
SET description = 'Create and edit operating expenses and internal tax-related records (not government e-filing)'
WHERE code = 'expenses.manage';

UPDATE erp_permissions
SET description = 'View operating expenses and internal tax-related records'
WHERE code = 'expenses.view';

UPDATE erp_permissions
SET description = 'Revenue, expenses, branch profitability, and financial reports (operational shop finance — not a full accounting package)'
WHERE code = 'finance.view';
