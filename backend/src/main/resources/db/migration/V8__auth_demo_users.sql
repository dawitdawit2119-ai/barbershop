-- Demo auth accounts (passwords hashed at startup by DemoAuthSeeder)
INSERT INTO users (id, organization_id, branch_id, email, password_hash, role)
VALUES
(
    '88888888-8888-8888-8888-222222222222',
    '11111111-1111-1111-1111-111111111111',
    NULL,
    'owner@kemekem.et',
    'PENDING_HASH',
    'OWNER'
),
(
    '88888888-8888-8888-8888-333333333333',
    '11111111-1111-1111-1111-111111111111',
    '22222222-2222-2222-2222-222222222222',
    'dawit@kemekem.et',
    'PENDING_HASH',
    'BARBER'
),
(
    '88888888-8888-8888-8888-444444444444',
    NULL,
    NULL,
    'samuel@customer.et',
    'PENDING_HASH',
    'CUSTOMER'
),
(
    '88888888-8888-8888-8888-555555555555',
    '11111111-1111-1111-1111-111111111111',
    '22222222-2222-2222-2222-222222222222',
    'reception@kemekem.et',
    'PENDING_HASH',
    'RECEPTIONIST'
)
ON CONFLICT (email) DO NOTHING;

UPDATE users SET password_hash = 'PENDING_HASH' WHERE email = 'admin@kemekem.et';
