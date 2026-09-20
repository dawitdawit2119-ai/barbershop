ALTER TABLE branches ADD COLUMN IF NOT EXISTS latitude NUMERIC(10, 7);
ALTER TABLE branches ADD COLUMN IF NOT EXISTS longitude NUMERIC(10, 7);

UPDATE branches SET latitude = 8.9806, longitude = 38.7578 WHERE id = '22222222-2222-2222-2222-222222222222';
UPDATE branches SET latitude = 9.0122, longitude = 38.7619 WHERE id = '22222222-2222-2222-2222-333333333333';
UPDATE branches SET latitude = 9.0204, longitude = 38.8024 WHERE id = '22222222-2222-2222-2222-444444444444';

CREATE TABLE IF NOT EXISTS slot_waitlist (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    branch_id UUID REFERENCES branches(id) ON DELETE CASCADE,
    customer_id UUID REFERENCES customers(id) ON DELETE SET NULL,
    customer_name VARCHAR(255) NOT NULL,
    customer_phone VARCHAR(50) NOT NULL,
    service_id UUID REFERENCES services(id) ON DELETE SET NULL,
    preferred_barber_id UUID REFERENCES barbers(id) ON DELETE SET NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'WAITING',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO subscription_plans (id, name, max_branches, max_barbers, monthly_price_etb)
VALUES
    ('eeeeeeee-eeee-eeee-eeee-111111111111', 'STARTER', 1, 5, 1500.00),
    ('eeeeeeee-eeee-eeee-eeee-222222222222', 'BUSINESS', 3, 15, 4500.00),
    ('eeeeeeee-eeee-eeee-eeee-333333333333', 'ENTERPRISE', 10, 50, 12000.00)
ON CONFLICT DO NOTHING;

INSERT INTO inventory_suppliers (id, name, contact_name, phone, email)
VALUES
    ('ffffffff-ffff-ffff-ffff-111111111111', 'Bole Beauty Supply', 'Helen T.', '+251911555001', 'supply@bole.et'),
    ('ffffffff-ffff-ffff-ffff-222222222222', 'Addis Grooming Wholesale', 'Mekonnen A.', '+251911555002', 'orders@agw.et')
ON CONFLICT DO NOTHING;
