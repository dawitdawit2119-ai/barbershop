-- Seed initial Organization
INSERT INTO organizations (id, name)
VALUES ('11111111-1111-1111-1111-111111111111', 'Kemekem Grooming Enterprise');

-- Seed Branches (Bole, Kazanchis, CMC)
INSERT INTO branches (id, organization_id, name, location_city, area, chairs_count, is_active)
VALUES
('22222222-2222-2222-2222-222222222222', '11111111-1111-1111-1111-111111111111', 'Kemekem Bole Branch', 'Addis Ababa', 'Bole', 6, TRUE),
('22222222-2222-2222-2222-333333333333', '11111111-1111-1111-1111-111111111111', 'Kemekem Kazanchis Branch', 'Addis Ababa', 'Kazanchis', 4, TRUE),
('22222222-2222-2222-2222-444444444444', '11111111-1111-1111-1111-111111111111', 'Kemekem CMC Branch', 'Addis Ababa', 'CMC', 4, TRUE);

-- Seed Services catalog for Bole
INSERT INTO services (id, branch_id, name, description, duration_minutes, price_etb)
VALUES
('33333333-3333-3333-3333-111111111111', '22222222-2222-2222-2222-222222222222', 'Low Fade Haircut', 'Precision low fade cut with razor lining', 25, 500.00),
('33333333-3333-3333-3333-222222222222', '22222222-2222-2222-2222-222222222222', 'Beard Trim & Sculpt', 'Beard shaping, oil treatment, and hot towel', 15, 200.00),
('33333333-3333-3333-3333-333333333333', '22222222-2222-2222-2222-222222222222', 'Full VIP Grooming Package', 'Haircut, beard sculpt, hair wash & face scrub', 50, 1100.00);

-- Seed Barbers
INSERT INTO barbers (id, branch_id, full_name, phone, rating, total_reviews, compensation_type, commission_rate, monthly_salary, chair_rent_weekly, is_available)
VALUES
('44444444-4444-4444-4444-111111111111', '22222222-2222-2222-2222-222222222222', 'Dawit Abera', '+251911001122', 4.95, 1284, 'COMMISSION', 40.00, 0.00, 0.00, TRUE),
('44444444-4444-4444-4444-222222222222', '22222222-2222-2222-2222-222222222222', 'Abel Tadesse', '+251911002233', 4.80, 890, 'FIXED_SALARY', 0.00, 18000.00, 0.00, TRUE),
('44444444-4444-4444-4444-333333333333', '22222222-2222-2222-2222-222222222222', 'Yonatan Bekele', '+251911003344', 4.90, 640, 'CHAIR_RENTAL', 0.00, 0.00, 4000.00, TRUE);

-- Seed Inventory Items
INSERT INTO inventory_items (id, branch_id, name, category, quantity, unit, min_threshold, price_etb)
VALUES
('55555555-5555-5555-5555-111111111111', '22222222-2222-2222-2222-222222222222', 'Single-edge Razor Blades', 'CONSUMABLE', 14, 'pcs', 20, 15.00),
('55555555-5555-5555-5555-222222222222', '22222222-2222-2222-2222-222222222222', 'Aftershave Cologne Spray', 'CONSUMABLE', 450, 'ml', 100, 250.00),
('55555555-5555-5555-5555-333333333333', '22222222-2222-2222-2222-222222222222', 'Matte Hair Pomade 100g', 'PRODUCT', 32, 'pcs', 10, 350.00);

-- Map Consumables to Haircut Service
INSERT INTO service_consumables (id, service_id, inventory_item_id, quantity_used)
VALUES
('66666666-6666-6666-6666-111111111111', '33333333-3333-3333-3333-111111111111', '55555555-5555-5555-5555-111111111111', 1),
('66666666-6666-6666-6666-222222222222', '33333333-3333-3333-3333-111111111111', '55555555-5555-5555-5555-222222222222', 2);
