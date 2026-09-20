-- Default booking deposit percent per organization (overridable via organization_settings)

INSERT INTO organization_settings (organization_id, setting_key, setting_value)
SELECT o.id, 'booking_deposit_percent', '30'
FROM organizations o
WHERE NOT EXISTS (
    SELECT 1 FROM organization_settings s
    WHERE s.organization_id = o.id AND s.setting_key = 'booking_deposit_percent'
);
