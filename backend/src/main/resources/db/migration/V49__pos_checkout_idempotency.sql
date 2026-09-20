-- Flyway Migration V49: client-supplied idempotency key for POS checkouts.
-- Mobile clients send a UUID operationId with each checkout so a retried request
-- (slow network, double tap, offline replay) never creates a second order.

ALTER TABLE pos_orders
    ADD COLUMN IF NOT EXISTS client_operation_id UUID;

CREATE UNIQUE INDEX IF NOT EXISTS uq_pos_orders_client_operation
    ON pos_orders (client_operation_id)
    WHERE client_operation_id IS NOT NULL;
