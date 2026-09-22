-- P0: Cash drawer operational workflow

ALTER TABLE pos_cash_drawers
    ADD COLUMN IF NOT EXISTS cash_in_etb NUMERIC(10, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS cash_out_etb NUMERIC(10, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS cash_refunds_etb NUMERIC(10, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS closed_by_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS close_notes TEXT;

-- Clean up any duplicate OPEN drawers before creating unique index: keep only the newest OPEN drawer per branch
UPDATE pos_cash_drawers
SET status = 'CLOSED',
    closed_at = COALESCE(closed_at, NOW()),
    close_notes = COALESCE(close_notes, 'Auto-closed duplicate OPEN drawer prior to migration')
WHERE status = 'OPEN'
  AND id NOT IN (
      SELECT DISTINCT ON (branch_id) id
      FROM pos_cash_drawers
      WHERE status = 'OPEN'
      ORDER BY branch_id, opened_at DESC, id DESC
  );

-- At most one open drawer per branch
CREATE UNIQUE INDEX IF NOT EXISTS uq_pos_cash_drawer_one_open_per_branch
    ON pos_cash_drawers (branch_id)
    WHERE status = 'OPEN';


CREATE TABLE IF NOT EXISTS pos_cash_drawer_movements (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    drawer_id UUID NOT NULL REFERENCES pos_cash_drawers(id) ON DELETE CASCADE,
    movement_type VARCHAR(20) NOT NULL,
    amount_etb NUMERIC(10, 2) NOT NULL,
    reason VARCHAR(255),
    reference_id UUID,
    created_by_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT pos_cash_drawer_movement_type_known
        CHECK (movement_type IN ('SALE', 'CASH_IN', 'CASH_OUT', 'REFUND')),
    CONSTRAINT pos_cash_drawer_movement_amount_positive
        CHECK (amount_etb > 0)
);

CREATE INDEX IF NOT EXISTS idx_pos_cash_drawer_movements_drawer
    ON pos_cash_drawer_movements (drawer_id, created_at);
