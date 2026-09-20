-- Phase 2: waitlist slot offers + booking deposit setting seed

ALTER TABLE slot_waitlist ADD COLUMN IF NOT EXISTS offered_start_time TIMESTAMPTZ;
ALTER TABLE slot_waitlist ADD COLUMN IF NOT EXISTS offered_end_time TIMESTAMPTZ;
ALTER TABLE slot_waitlist ADD COLUMN IF NOT EXISTS offered_barber_id UUID REFERENCES barbers(id);
ALTER TABLE slot_waitlist ADD COLUMN IF NOT EXISTS offered_service_id UUID REFERENCES services(id);
ALTER TABLE slot_waitlist ADD COLUMN IF NOT EXISTS expires_at TIMESTAMPTZ;
ALTER TABLE slot_waitlist ADD COLUMN IF NOT EXISTS source_appointment_id UUID REFERENCES appointments(id);

CREATE INDEX IF NOT EXISTS idx_slot_waitlist_customer_status ON slot_waitlist (customer_id, status);
