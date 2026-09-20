INSERT INTO loyalty_accounts (id, customer_id, barber_id, points_balance, vip_tier)
VALUES (
    'bbbbbbbb-bbbb-bbbb-bbbb-111111111111',
    '77777777-7777-7777-7777-111111111111',
    '44444444-4444-4444-4444-111111111111',
    800,
    'SILVER'
)
ON CONFLICT DO NOTHING;
