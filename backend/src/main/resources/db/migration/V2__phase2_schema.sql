-- 11. Service Consumable Mapping (Auto-depletion rules)
CREATE TABLE service_consumables (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    service_id UUID REFERENCES services(id) ON DELETE CASCADE,
    inventory_item_id UUID REFERENCES inventory_items(id) ON DELETE CASCADE,
    quantity_used INT NOT NULL DEFAULT 1,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 12. Barber-Specific Loyalty Accounts
CREATE TABLE loyalty_accounts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    customer_id UUID REFERENCES customers(id) ON DELETE CASCADE,
    barber_id UUID REFERENCES barbers(id) ON DELETE CASCADE,
    points_balance INT NOT NULL DEFAULT 0,
    vip_tier VARCHAR(50) DEFAULT 'STANDARD', -- STANDARD, SILVER, GOLD, VIP
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 13. Memberships Packages (e.g. Fresh Cut, VIP)
CREATE TABLE memberships (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL, -- e.g., 'Fresh Cut', 'VIP Platinum'
    monthly_price_etb NUMERIC(10, 2) NOT NULL,
    haircuts_allowed INT NOT NULL,
    beard_trims_allowed INT NOT NULL,
    product_discount_pct NUMERIC(5, 2) DEFAULT 5.00,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 14. Customer Subscribed Memberships
CREATE TABLE customer_memberships (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    customer_id UUID REFERENCES customers(id) ON DELETE CASCADE,
    membership_id UUID REFERENCES memberships(id) ON DELETE CASCADE,
    remaining_haircuts INT NOT NULL,
    remaining_beard_trims INT NOT NULL,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'ACTIVE', -- ACTIVE, EXPIRED, CANCELLED
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 15. WhatsApp & Notification Logs
CREATE TABLE notification_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    customer_id UUID REFERENCES customers(id) ON DELETE SET NULL,
    recipient_phone VARCHAR(50) NOT NULL,
    channel VARCHAR(50) NOT NULL DEFAULT 'WHATSAPP', -- WHATSAPP, SMS, PUSH
    message_type VARCHAR(50) NOT NULL, -- BOOKING_CONFIRMATION, QUEUE_YOU_ARE_NEXT, REBOOKING_REMINDER
    payload TEXT NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'SENT',
    sent_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);
