-- ERP permissions & dynamic roles

CREATE TABLE erp_permissions (
    code VARCHAR(80) PRIMARY KEY,
    module VARCHAR(40) NOT NULL,
    label VARCHAR(120) NOT NULL,
    description TEXT
);

CREATE TABLE erp_roles (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,
    code VARCHAR(60) NOT NULL,
    name VARCHAR(120) NOT NULL,
    description TEXT,
    is_system BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (organization_id, code)
);

CREATE TABLE erp_role_permissions (
    role_id UUID NOT NULL REFERENCES erp_roles(id) ON DELETE CASCADE,
    permission_code VARCHAR(80) NOT NULL REFERENCES erp_permissions(code) ON DELETE CASCADE,
    PRIMARY KEY (role_id, permission_code)
);

ALTER TABLE users ADD COLUMN IF NOT EXISTS display_name VARCHAR(120);
ALTER TABLE users ADD COLUMN IF NOT EXISTS barber_id UUID REFERENCES barbers(id);
ALTER TABLE users ADD COLUMN IF NOT EXISTS erp_role_id UUID REFERENCES erp_roles(id);

-- Permission catalog
INSERT INTO erp_permissions (code, module, label, description) VALUES
('dashboard.view', 'dashboard', 'View dashboard', 'Organization overview and KPIs'),
('branches.view', 'branches', 'View branches', 'List and inspect branches'),
('branches.manage', 'branches', 'Manage branches', 'Create and update branches'),
('users.view', 'users', 'View users', 'List staff accounts'),
('users.manage', 'users', 'Manage users', 'Create and update staff accounts'),
('roles.view', 'roles', 'View roles', 'List roles and permissions'),
('roles.manage', 'roles', 'Manage roles', 'Create custom roles and assign permissions'),
('services.view', 'catalog', 'View services', 'View service catalog'),
('services.manage', 'catalog', 'Manage services', 'Create and edit services'),
('barbers.view', 'catalog', 'View barbers', 'View barber roster'),
('barbers.manage', 'catalog', 'Manage barbers', 'Create and edit barbers and schedules'),
('inventory.view', 'inventory', 'View inventory', 'View stock levels'),
('inventory.manage', 'inventory', 'Manage inventory', 'Adjust stock and thresholds'),
('procurement.view', 'procurement', 'View procurement', 'View suppliers and purchase orders'),
('procurement.manage', 'procurement', 'Manage procurement', 'Create and receive purchase orders'),
('payments.view', 'payments', 'View payments', 'View manual payment submissions'),
('payments.verify', 'payments', 'Verify payments', 'Approve or reject manual payments'),
('live.view', 'operations', 'View live shop', 'Live floor and chair matrix'),
('queue.view', 'operations', 'View queue', 'View walk-in queue'),
('queue.manage', 'operations', 'Manage queue', 'Update queue status'),
('reviews.view', 'engagement', 'View reviews', 'View customer reviews'),
('reviews.respond', 'engagement', 'Respond to reviews', 'Post owner responses'),
('notifications.view', 'engagement', 'View notifications', 'View notification logs'),
('staff.view', 'staff', 'View staff economics', 'View payout and revenue reports');

-- System roles (organization_id NULL = global templates)
INSERT INTO erp_roles (id, organization_id, code, name, description, is_system) VALUES
('aaaaaaaa-aaaa-aaaa-aaaa-000000000001', NULL, 'OWNER', 'Owner', 'Full organization control', TRUE),
('aaaaaaaa-aaaa-aaaa-aaaa-000000000002', NULL, 'ADMIN', 'Administrator', 'Full admin access', TRUE),
('aaaaaaaa-aaaa-aaaa-aaaa-000000000003', NULL, 'BRANCH_MANAGER', 'Branch Manager', 'Branch operations lead', TRUE),
('aaaaaaaa-aaaa-aaaa-aaaa-000000000004', NULL, 'RECEPTIONIST', 'Receptionist', 'Front desk operations', TRUE),
('aaaaaaaa-aaaa-aaaa-aaaa-000000000005', NULL, 'INVENTORY_MANAGER', 'Inventory Manager', 'Stock and procurement', TRUE),
('aaaaaaaa-aaaa-aaaa-aaaa-000000000006', NULL, 'CASHIER', 'Cashier', 'POS and payments', TRUE),
('aaaaaaaa-aaaa-aaaa-aaaa-000000000007', NULL, 'BARBER', 'Barber', 'Barber workspace', TRUE);

-- OWNER & ADMIN: all permissions
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
CROSS JOIN erp_permissions p
WHERE r.code IN ('OWNER', 'ADMIN') AND r.organization_id IS NULL;

-- BRANCH_MANAGER
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
JOIN erp_permissions p ON p.code IN (
    'dashboard.view', 'branches.view', 'users.view', 'roles.view',
    'services.view', 'services.manage', 'barbers.view', 'barbers.manage',
    'inventory.view', 'procurement.view', 'payments.view', 'live.view',
    'queue.view', 'queue.manage', 'reviews.view', 'reviews.respond',
    'notifications.view', 'staff.view'
)
WHERE r.code = 'BRANCH_MANAGER' AND r.organization_id IS NULL;

-- RECEPTIONIST
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
JOIN erp_permissions p ON p.code IN (
    'dashboard.view', 'payments.view', 'payments.verify', 'live.view',
    'queue.view', 'queue.manage', 'notifications.view'
)
WHERE r.code = 'RECEPTIONIST' AND r.organization_id IS NULL;

-- INVENTORY_MANAGER
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
JOIN erp_permissions p ON p.code IN (
    'dashboard.view', 'inventory.view', 'inventory.manage',
    'procurement.view', 'procurement.manage'
)
WHERE r.code = 'INVENTORY_MANAGER' AND r.organization_id IS NULL;

-- CASHIER
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
JOIN erp_permissions p ON p.code IN (
    'dashboard.view', 'payments.view', 'live.view', 'queue.view'
)
WHERE r.code = 'CASHIER' AND r.organization_id IS NULL;

-- BARBER
INSERT INTO erp_role_permissions (role_id, permission_code)
SELECT r.id, p.code
FROM erp_roles r
JOIN erp_permissions p ON p.code IN ('live.view', 'staff.view')
WHERE r.code = 'BARBER' AND r.organization_id IS NULL;
