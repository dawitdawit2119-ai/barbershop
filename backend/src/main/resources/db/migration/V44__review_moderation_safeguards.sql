-- Review moderation safeguards: immutable appointment binding, edit/response metadata.

ALTER TABLE reviews
    ALTER COLUMN appointment_id SET NOT NULL,
    ALTER COLUMN customer_id SET NOT NULL,
    ALTER COLUMN barber_id SET NOT NULL;

ALTER TABLE reviews
    ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    ADD COLUMN IF NOT EXISTS edited_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS owner_responded_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS owner_responded_by UUID REFERENCES users(id);

-- Ensure moderated_by exists (added in V17; safe if already present).
ALTER TABLE reviews
    ADD COLUMN IF NOT EXISTS moderated_by UUID REFERENCES users(id);

-- Reviews cannot be reassigned to another appointment.
CREATE OR REPLACE FUNCTION prevent_review_appointment_reassign()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.appointment_id IS DISTINCT FROM OLD.appointment_id THEN
        RAISE EXCEPTION 'Review cannot be moved to another appointment';
    END IF;
    IF TG_OP = 'UPDATE' AND NEW.customer_id IS DISTINCT FROM OLD.customer_id THEN
        RAISE EXCEPTION 'Review customer cannot be changed';
    END IF;
    IF TG_OP = 'UPDATE' AND NEW.barber_id IS DISTINCT FROM OLD.barber_id THEN
        RAISE EXCEPTION 'Review barber cannot be changed';
    END IF;
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_reviews_immutable_links ON reviews;
CREATE TRIGGER trg_reviews_immutable_links
    BEFORE UPDATE ON reviews
    FOR EACH ROW
    EXECUTE PROCEDURE prevent_review_appointment_reassign();

CREATE INDEX IF NOT EXISTS idx_reviews_customer_created
    ON reviews (customer_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_reviews_status_created
    ON reviews (status, created_at DESC)
    WHERE status = 'PENDING';
