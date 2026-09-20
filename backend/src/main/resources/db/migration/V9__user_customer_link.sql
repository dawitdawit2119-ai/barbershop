ALTER TABLE users ADD COLUMN IF NOT EXISTS customer_id UUID REFERENCES customers(id) ON DELETE SET NULL;

UPDATE users
SET customer_id = '77777777-7777-7777-7777-111111111111'
WHERE email = 'samuel@customer.et';
