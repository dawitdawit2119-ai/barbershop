-- Idempotent offline mutation log (operationId = client UUID).

CREATE TABLE offline_operations (
    operation_id UUID PRIMARY KEY,
    device_id VARCHAR(128) NOT NULL,
    user_id UUID NOT NULL REFERENCES users(id),
    organization_id UUID REFERENCES organizations(id),
    client_timestamp TIMESTAMPTZ NOT NULL,
    operation_type VARCHAR(64) NOT NULL,
    payload_json TEXT NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'APPLIED',
    result_json TEXT,
    error_message TEXT,
    processed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_offline_operations_user_processed
    ON offline_operations (user_id, processed_at DESC);

CREATE INDEX idx_offline_operations_device
    ON offline_operations (device_id, processed_at DESC);

CREATE INDEX idx_offline_operations_type
    ON offline_operations (operation_type, processed_at DESC);
