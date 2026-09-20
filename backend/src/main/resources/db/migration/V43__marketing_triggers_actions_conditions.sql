-- Expand marketing rules: trigger / action / conditions (bounded automation, not a campaign platform).

ALTER TABLE marketing_rules
    ADD COLUMN IF NOT EXISTS trigger_type VARCHAR(40),
    ADD COLUMN IF NOT EXISTS action_type VARCHAR(40),
    ADD COLUMN IF NOT EXISTS branch_id UUID REFERENCES branches(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS service_id UUID REFERENCES services(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS min_spend_etb NUMERIC(12, 2),
    ADD COLUMN IF NOT EXISTS min_visit_count INT,
    ADD COLUMN IF NOT EXISTS loyalty_milestone_visits INT,
    ADD COLUMN IF NOT EXISTS loyalty_points_reward INT;

UPDATE marketing_rules
SET trigger_type = CASE rule_type
        WHEN 'REBOOKING_REMINDER' THEN 'CUSTOMER_INACTIVE'
        WHEN 'BIRTHDAY_OFFER' THEN 'BIRTHDAY'
        WHEN 'VIP_REWARD' THEN 'LOYALTY_MILESTONE'
        ELSE COALESCE(trigger_type, 'CUSTOMER_INACTIVE')
    END
WHERE trigger_type IS NULL;

UPDATE marketing_rules
SET action_type = COALESCE(action_type, channel, 'SMS')
WHERE action_type IS NULL;

ALTER TABLE marketing_rules
    ALTER COLUMN trigger_type SET DEFAULT 'CUSTOMER_INACTIVE',
    ALTER COLUMN action_type SET DEFAULT 'SMS';

UPDATE marketing_rules SET trigger_type = 'CUSTOMER_INACTIVE' WHERE trigger_type IS NULL;
UPDATE marketing_rules SET action_type = 'SMS' WHERE action_type IS NULL;

ALTER TABLE marketing_rules
    ALTER COLUMN trigger_type SET NOT NULL,
    ALTER COLUMN action_type SET NOT NULL;

CREATE INDEX IF NOT EXISTS idx_marketing_rules_org_trigger
    ON marketing_rules (organization_id, trigger_type)
    WHERE is_active = TRUE;

ALTER TABLE customers
    ADD COLUMN IF NOT EXISTS date_of_birth DATE;

ALTER TABLE loyalty_ledger
    ALTER COLUMN appointment_id DROP NOT NULL;
