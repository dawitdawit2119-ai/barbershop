CREATE TABLE IF NOT EXISTS customer_haircut_photos (
    history_id UUID NOT NULL REFERENCES customer_haircut_history(id) ON DELETE CASCADE,
    photo_url  VARCHAR(512) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_haircut_photos_history ON customer_haircut_photos(history_id);
