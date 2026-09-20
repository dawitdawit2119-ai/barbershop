-- P0: Queue correctness — Postgres authoritative, Redis rebuildable cache

CREATE TABLE IF NOT EXISTS branch_queue_counters (
    branch_id UUID PRIMARY KEY REFERENCES branches(id) ON DELETE CASCADE,
    next_number INT NOT NULL DEFAULT 1
);

INSERT INTO branch_queue_counters (branch_id, next_number)
SELECT b.id, COALESCE(MAX(q.queue_number), 0) + 1
FROM branches b
LEFT JOIN walkin_queue q ON q.branch_id = b.id
GROUP BY b.id
ON CONFLICT (branch_id) DO NOTHING;

ALTER TABLE walkin_queue
    ADD COLUMN IF NOT EXISTS version BIGINT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS priority INT NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS notified_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS notify_expires_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'walkin_queue_status_known'
    ) THEN
        ALTER TABLE walkin_queue
            ADD CONSTRAINT walkin_queue_status_known
            CHECK (status IN (
                'WAITING', 'NOTIFIED', 'IN_CHAIR', 'COMPLETED', 'SKIPPED', 'CANCELLED'
            ));
    END IF;
END $$;

-- One active ticket per phone per branch
CREATE UNIQUE INDEX IF NOT EXISTS uq_walkin_active_phone_per_branch
    ON walkin_queue (branch_id, lower(btrim(customer_phone)))
    WHERE status IN ('WAITING', 'NOTIFIED', 'IN_CHAIR');

CREATE INDEX IF NOT EXISTS idx_walkin_active_order
    ON walkin_queue (branch_id, priority DESC, queue_number ASC)
    WHERE status IN ('WAITING', 'NOTIFIED', 'IN_CHAIR');

CREATE INDEX IF NOT EXISTS idx_walkin_notify_expiry
    ON walkin_queue (notify_expires_at)
    WHERE status = 'NOTIFIED' AND notify_expires_at IS NOT NULL;
