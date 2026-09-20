-- Extra mock rows that DemoMediaSeeder will attach MinIO photos to on startup.
-- Image URLs are NOT stored here — the backend seeder uploads to MinIO and writes URLs.

UPDATE customers
SET face_shape = COALESCE(face_shape, 'oval'),
    hair_type = COALESCE(hair_type, 'wavy'),
    preferred_style = COALESCE(preferred_style, 'Low Fade + Textured Crop'),
    maintenance_level = COALESCE(maintenance_level, 'MEDIUM')
WHERE id = '77777777-7777-7777-7777-111111111111';

INSERT INTO customer_haircut_history (id, customer_id, barber_id, appointment_id, service_name, guard_sides, neckline, beard_notes, custom_notes)
VALUES
(
    '77777777-7777-7777-7777-333333333333',
    '77777777-7777-7777-7777-111111111111',
    '44444444-4444-4444-4444-222222222222',
    NULL,
    'Beard Trim & Sculpt',
    NULL,
    NULL,
    'Sharp cheek line, soft neck',
    'Keep mustache fuller'
),
(
    '77777777-7777-7777-7777-444444444444',
    '77777777-7777-7777-7777-111111111111',
    '44444444-4444-4444-4444-333333333333',
    '99999999-9999-9999-9999-222222222222',
    'Full VIP Grooming Package',
    '#0.5 skin sides',
    'Squared neckline',
    'Full beard sculpt',
    'Photo for passport — VIP package'
)
ON CONFLICT (id) DO NOTHING;
