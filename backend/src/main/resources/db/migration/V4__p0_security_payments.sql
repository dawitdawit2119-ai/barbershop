-- 16. Users Table for Authentication & Multi-Tenant Security
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE,
    branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL DEFAULT 'CUSTOMER', -- OWNER, ADMIN, BRANCH_MANAGER, RECEPTIONIST, BARBER, CASHIER, CUSTOMER
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    refresh_token VARCHAR(512),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 17. Payment Transactions & Chapa Integration
CREATE TABLE payment_transactions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    appointment_id UUID REFERENCES appointments(id) ON DELETE SET NULL,
    pos_order_id UUID REFERENCES pos_orders(id) ON DELETE SET NULL,
    tx_ref VARCHAR(255) UNIQUE NOT NULL,
    provider VARCHAR(50) NOT NULL DEFAULT 'CHAPA', -- CHAPA, TELEBIRR, CASH
    amount_etb NUMERIC(10, 2) NOT NULL,
    status VARCHAR(50) NOT NULL DEFAULT 'PENDING', -- PENDING, SUCCESS, FAILED, REFUNDED
    raw_response TEXT,
    idempotency_key VARCHAR(255) UNIQUE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 18. Audit Logging for Security & Financial Transactions
CREATE TABLE audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    user_email VARCHAR(255),
    action VARCHAR(100) NOT NULL, -- E.g., PRICE_CHANGE, REFUND_ISSUED, ROLE_GRANTED
    entity_name VARCHAR(100) NOT NULL,
    entity_id VARCHAR(255),
    old_values TEXT,
    new_values TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 19. POS Cash Drawer & End-of-Day Reconciliation
CREATE TABLE pos_cash_drawers (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    branch_id UUID REFERENCES branches(id) ON DELETE CASCADE,
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    opening_balance_etb NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    cash_sales_etb NUMERIC(10, 2) DEFAULT 0.00,
    closing_balance_etb NUMERIC(10, 2),
    variance_etb NUMERIC(10, 2) DEFAULT 0.00,
    status VARCHAR(50) NOT NULL DEFAULT 'OPEN', -- OPEN, CLOSED
    opened_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    closed_at TIMESTAMP WITH TIME ZONE
);
