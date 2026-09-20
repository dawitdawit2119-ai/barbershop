-- Phase 1 completion: multi-line POs, tenant-scoped suppliers, POS tax

ALTER TABLE inventory_suppliers ADD COLUMN IF NOT EXISTS organization_id UUID REFERENCES organizations(id) ON DELETE CASCADE;
CREATE INDEX IF NOT EXISTS idx_suppliers_org ON inventory_suppliers (organization_id);

ALTER TABLE pos_orders ADD COLUMN IF NOT EXISTS tax_etb NUMERIC(10, 2) NOT NULL DEFAULT 0.00;

CREATE TABLE purchase_order_lines (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    purchase_order_id UUID NOT NULL REFERENCES purchase_orders(id) ON DELETE CASCADE,
    inventory_item_id UUID NOT NULL REFERENCES inventory_items(id) ON DELETE RESTRICT,
    quantity_ordered INT NOT NULL,
    unit_cost_etb NUMERIC(10, 2) NOT NULL,
    line_total_etb NUMERIC(10, 2) NOT NULL
);

CREATE INDEX idx_po_lines_order ON purchase_order_lines (purchase_order_id);

INSERT INTO purchase_order_lines (purchase_order_id, inventory_item_id, quantity_ordered, unit_cost_etb, line_total_etb)
SELECT id, inventory_item_id, quantity_ordered, unit_cost_etb, total_cost_etb
FROM purchase_orders
WHERE inventory_item_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM purchase_order_lines pol WHERE pol.purchase_order_id = purchase_orders.id);

ALTER TABLE purchase_orders ALTER COLUMN inventory_item_id DROP NOT NULL;
ALTER TABLE purchase_orders ALTER COLUMN quantity_ordered DROP NOT NULL;
ALTER TABLE purchase_orders ALTER COLUMN unit_cost_etb DROP NOT NULL;

-- Backfill supplier organization from any branch PO when missing
UPDATE inventory_suppliers s
SET organization_id = b.organization_id
FROM purchase_orders po
JOIN branches b ON b.id = po.branch_id
WHERE po.supplier_id = s.id
  AND s.organization_id IS NULL
  AND b.organization_id IS NOT NULL;
