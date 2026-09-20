-- 20. Manual Payment Verification Engine (Leul Verifier)
CREATE TABLE manual_payment_submissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID REFERENCES appointments(id) ON DELETE CASCADE,
    customer_id UUID REFERENCES customers(id) ON DELETE SET NULL,
    sender_name VARCHAR(255) NOT NULL,
    sender_phone VARCHAR(50) NOT NULL,
    payment_method VARCHAR(50) NOT NULL DEFAULT 'TELEBIRR', -- TELEBIRR, CBE_BIRR, BANK_TRANSFER
    transaction_reference VARCHAR(255) NOT NULL, -- E.g., TX987654321
    amount_etb NUMERIC(10, 2) NOT NULL,
    receipt_photo_url VARCHAR(512),
    status VARCHAR(50) NOT NULL DEFAULT 'SUBMITTED', -- SUBMITTED, VERIFYING, VERIFIED, REJECTED
    verifier_notes TEXT,
    verified_by_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    verified_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);
