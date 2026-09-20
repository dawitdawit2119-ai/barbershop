-- Demo customer, appointment, history, and queue data for integrated frontend testing

INSERT INTO customers (id, full_name, phone, favorite_barber_id, preferred_payment, total_visits, average_spend_etb)
VALUES (
    '77777777-7777-7777-7777-111111111111',
    'Samuel Abera',
    '+251911223344',
    '44444444-4444-4444-4444-111111111111',
    'TELEBIRR',
    12,
    620.00
);

INSERT INTO customer_haircut_history (id, customer_id, barber_id, service_name, guard_sides, neckline, beard_notes, custom_notes)
VALUES (
    '77777777-7777-7777-7777-222222222222',
    '77777777-7777-7777-7777-111111111111',
    '44444444-4444-4444-4444-111111111111',
    'Low Fade + Beard Trim',
    '#1 sides',
    'Natural neckline',
    'Light beard trim line',
    'Keep beard line natural'
);

INSERT INTO appointments (id, branch_id, barber_id, customer_id, service_id, start_time, end_time, status, notes)
VALUES (
    '99999999-9999-9999-9999-111111111111',
    '22222222-2222-2222-2222-222222222222',
    '44444444-4444-4444-4444-111111111111',
    '77777777-7777-7777-7777-111111111111',
    '33333333-3333-3333-3333-111111111111',
    (CURRENT_DATE + TIME '10:30:00') AT TIME ZONE 'Africa/Addis_Ababa',
    (CURRENT_DATE + TIME '10:55:00') AT TIME ZONE 'Africa/Addis_Ababa',
    'BOOKED',
    '#1 sides, natural beard line'
);

INSERT INTO users (id, organization_id, branch_id, email, password_hash, role)
VALUES (
    '88888888-8888-8888-8888-111111111111',
    '11111111-1111-1111-1111-111111111111',
    '22222222-2222-2222-2222-222222222222',
    'admin@kemekem.et',
    'not-hashed-demo',
    'ADMIN'
);

INSERT INTO walkin_queue (id, branch_id, customer_id, customer_name, customer_phone, queue_number, status, estimated_wait_minutes, checked_in_at)
VALUES
(
    'aaaaaaaa-aaaa-aaaa-aaaa-111111111111',
    '22222222-2222-2222-2222-222222222222',
    '77777777-7777-7777-7777-111111111111',
    'Dawit Kebede',
    '+251911000001',
    1,
    'WAITING',
    5,
    CURRENT_TIMESTAMP - INTERVAL '10 minutes'
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-222222222222',
    '22222222-2222-2222-2222-222222222222',
    NULL,
    'Abel Girma',
    '+251911000002',
    2,
    'WAITING',
    15,
    CURRENT_TIMESTAMP - INTERVAL '5 minutes'
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-333333333333',
    '22222222-2222-2222-2222-222222222222',
    NULL,
    'Yonatan Bekele',
    '+251911000003',
    3,
    'WAITING',
    25,
    CURRENT_TIMESTAMP - INTERVAL '2 minutes'
);
