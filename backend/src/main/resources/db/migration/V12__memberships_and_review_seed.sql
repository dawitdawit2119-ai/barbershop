INSERT INTO memberships (id, name, monthly_price_etb, haircuts_allowed, beard_trims_allowed, product_discount_pct, is_active)
VALUES
(
    'cccccccc-cccc-cccc-cccc-111111111111',
    'Fresh Cut',
    1200.00,
    4,
    2,
    5.00,
    TRUE
),
(
    'cccccccc-cccc-cccc-cccc-222222222222',
    'VIP Platinum',
    2500.00,
    8,
    4,
    15.00,
    TRUE
)
ON CONFLICT DO NOTHING;

INSERT INTO customer_memberships (id, customer_id, membership_id, remaining_haircuts, remaining_beard_trims, expires_at, status)
VALUES (
    'dddddddd-dddd-dddd-dddd-111111111111',
    '77777777-7777-7777-7777-111111111111',
    'cccccccc-cccc-cccc-cccc-111111111111',
    3,
    2,
    CURRENT_TIMESTAMP + INTERVAL '25 days',
    'ACTIVE'
)
ON CONFLICT DO NOTHING;

INSERT INTO appointments (id, branch_id, barber_id, customer_id, service_id, start_time, end_time, status, notes)
VALUES (
    '99999999-9999-9999-9999-222222222222',
    '22222222-2222-2222-2222-222222222222',
    '44444444-4444-4444-4444-111111111111',
    '77777777-7777-7777-7777-111111111111',
    '33333333-3333-3333-3333-111111111111',
    (CURRENT_DATE - INTERVAL '3 days') + TIME '14:00:00',
    (CURRENT_DATE - INTERVAL '3 days') + TIME '14:25:00',
    'COMPLETED',
    'Low fade, ready for review'
)
ON CONFLICT DO NOTHING;
