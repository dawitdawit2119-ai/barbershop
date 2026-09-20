-- Device push tokens + demo BRANCH_MANAGER

CREATE TABLE IF NOT EXISTS device_push_tokens (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token VARCHAR(512) NOT NULL,
    platform VARCHAR(32) NOT NULL,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_device_push_tokens_token UNIQUE (token)
);

CREATE INDEX IF NOT EXISTS idx_device_push_tokens_user_id ON device_push_tokens (user_id);

-- Demo branch manager (password hashed at runtime by DemoAuthSeeder)
INSERT INTO users (id, organization_id, branch_id, email, password_hash, role, is_active)
VALUES (
    '88888888-8888-8888-8888-777777777777',
    '11111111-1111-1111-1111-111111111111',
    '22222222-2222-2222-2222-222222222222',
    'manager@kemekem.et',
    'not-hashed-demo',
    'BRANCH_MANAGER',
    TRUE
)
ON CONFLICT (id) DO NOTHING;
