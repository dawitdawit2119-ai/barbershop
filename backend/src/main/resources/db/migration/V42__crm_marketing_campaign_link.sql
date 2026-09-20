-- Link marketing campaign sends to notification delivery logs for analytics.

ALTER TABLE notification_logs
    ADD COLUMN IF NOT EXISTS marketing_rule_id UUID REFERENCES marketing_rules(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_notification_logs_marketing_rule
    ON notification_logs (marketing_rule_id, sent_at);
