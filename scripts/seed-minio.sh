#!/usr/bin/env bash
# Upload demo fixtures to MinIO and link photo URLs in Postgres.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
FIXTURES="$ROOT_DIR/scripts/fixtures/images"
PUBLIC="${MINIO_PUBLIC_ENDPOINT:-http://localhost:9010}"
HAIRCUT_BUCKET="haircut-history"
PORTFOLIO_BUCKET="barber-portfolios"
SAMUEL="77777777-7777-7777-7777-111111111111"
HISTORY_LOW="77777777-7777-7777-7777-222222222222"
HISTORY_BEARD="77777777-7777-7777-7777-333333333333"
HISTORY_VIP="77777777-7777-7777-7777-444444444444"
DAWIT="44444444-4444-4444-4444-111111111111"
ABEL="44444444-4444-4444-4444-222222222222"
NETWORK="$(docker inspect barbershop-minio -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}}{{end}}' 2>/dev/null || true)"

if [[ ! -d "$FIXTURES" ]]; then
  echo "Generating fixtures..."
  python3 "$ROOT_DIR/scripts/generate-demo-images.py"
fi

if [[ -z "$NETWORK" ]]; then
  echo "MinIO container barbershop-minio is not running. Start with: make up"
  exit 1
fi

echo "Uploading demo images to MinIO via mc ($NETWORK)..."

docker run --rm --network "$NETWORK" \
  -v "$FIXTURES:/fixtures:ro" \
  --entrypoint /bin/sh \
  minio/mc:latest -c "
set -e
mc alias set local http://minio:9000 minioadmin minioadminpassword
mc mb -p local/$HAIRCUT_BUCKET || true
mc mb -p local/$PORTFOLIO_BUCKET || true
mc anonymous set download local/$HAIRCUT_BUCKET || true
mc anonymous set download local/$PORTFOLIO_BUCKET || true

mc cp /fixtures/haircut-low-fade.jpg local/$HAIRCUT_BUCKET/$SAMUEL/demo-low-fade-original.jpg
mc cp /fixtures/haircut-beard-trim.jpg local/$HAIRCUT_BUCKET/$SAMUEL/demo-beard-trim-original.jpg
mc cp /fixtures/haircut-vip-groom.jpg local/$HAIRCUT_BUCKET/$SAMUEL/demo-vip-groom-original.jpg
mc cp /fixtures/style-low-fade-crop.jpg local/$HAIRCUT_BUCKET/styles/low-fade-textured-crop.jpg
mc cp /fixtures/style-mid-fade.jpg local/$HAIRCUT_BUCKET/styles/mid-fade-clean-crop.jpg
mc cp /fixtures/style-taper-curly.jpg local/$HAIRCUT_BUCKET/styles/taper-fade-curly-top.jpg
mc cp /fixtures/style-high-fade-quiff.jpg local/$HAIRCUT_BUCKET/styles/high-fade-quiff.jpg
mc cp /fixtures/style-skin-fade.jpg local/$HAIRCUT_BUCKET/styles/skin-fade-beard-lineup.jpg
mc cp /fixtures/style-buzz-taper.jpg local/$HAIRCUT_BUCKET/styles/buzz-cut-soft-taper.jpg
mc cp /fixtures/receipt-telebirr.jpg local/$HAIRCUT_BUCKET/receipts/demo-telebirr-450.jpg
mc cp /fixtures/portfolio-dawit-1.jpg local/$PORTFOLIO_BUCKET/$DAWIT/look-1.jpg
mc cp /fixtures/portfolio-dawit-2.jpg local/$PORTFOLIO_BUCKET/$DAWIT/look-2.jpg
mc cp /fixtures/portfolio-abel-1.jpg local/$PORTFOLIO_BUCKET/$ABEL/look-1.jpg
mc ls --recursive local/$HAIRCUT_BUCKET
mc ls --recursive local/$PORTFOLIO_BUCKET
"

echo "Linking photo URLs in Postgres..."
docker compose -f "$ROOT_DIR/docker-compose.yml" exec -T postgres \
  psql -U barbershop_user -d barbershop_db <<SQL
INSERT INTO customer_haircut_history (id, customer_id, barber_id, service_name, beard_notes, custom_notes)
VALUES
('$HISTORY_BEARD', '$SAMUEL', '44444444-4444-4444-4444-222222222222', 'Beard Trim & Sculpt', 'Sharp cheek line, soft neck', 'Keep mustache fuller'),
('$HISTORY_VIP', '$SAMUEL', '44444444-4444-4444-4444-333333333333', 'Full VIP Grooming Package', 'Full beard sculpt', 'Photo for passport — VIP package')
ON CONFLICT (id) DO NOTHING;

DELETE FROM customer_haircut_photos WHERE history_id IN ('$HISTORY_LOW', '$HISTORY_BEARD', '$HISTORY_VIP');

INSERT INTO customer_haircut_photos (history_id, photo_url) VALUES
('$HISTORY_LOW', '$PUBLIC/$HAIRCUT_BUCKET/$SAMUEL/demo-low-fade-original.jpg'),
('$HISTORY_BEARD', '$PUBLIC/$HAIRCUT_BUCKET/$SAMUEL/demo-beard-trim-original.jpg'),
('$HISTORY_VIP', '$PUBLIC/$HAIRCUT_BUCKET/$SAMUEL/demo-vip-groom-original.jpg');

UPDATE customers
SET face_shape = COALESCE(face_shape, 'oval'),
    hair_type = COALESCE(hair_type, 'wavy'),
    preferred_style = COALESCE(preferred_style, 'Low Fade + Textured Crop'),
    maintenance_level = COALESCE(maintenance_level, 'MEDIUM')
WHERE id = '$SAMUEL'
  AND EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_name = 'customers' AND column_name = 'face_shape'
  );

DO \$\$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'style_catalog') THEN
    UPDATE style_catalog SET image_url = '$PUBLIC/$HAIRCUT_BUCKET/styles/low-fade-textured-crop.jpg' WHERE style_name = 'Low Fade + Textured Crop';
    UPDATE style_catalog SET image_url = '$PUBLIC/$HAIRCUT_BUCKET/styles/mid-fade-clean-crop.jpg' WHERE style_name = 'Mid Fade + Clean Crop';
    UPDATE style_catalog SET image_url = '$PUBLIC/$HAIRCUT_BUCKET/styles/taper-fade-curly-top.jpg' WHERE style_name = 'Taper Fade + Curly Top';
    UPDATE style_catalog SET image_url = '$PUBLIC/$HAIRCUT_BUCKET/styles/high-fade-quiff.jpg' WHERE style_name = 'High Fade + Quiff';
    UPDATE style_catalog SET image_url = '$PUBLIC/$HAIRCUT_BUCKET/styles/skin-fade-beard-lineup.jpg' WHERE style_name = 'Skin Fade + Beard Lineup';
    UPDATE style_catalog SET image_url = '$PUBLIC/$HAIRCUT_BUCKET/styles/buzz-cut-soft-taper.jpg' WHERE style_name = 'Buzz Cut + Soft Taper';
  END IF;
END \$\$;

INSERT INTO manual_payment_submissions (
  id, appointment_id, customer_id, sender_name, sender_phone, payment_method,
  transaction_reference, amount_etb, receipt_photo_url, status
) VALUES (
  'eeeeeeee-eeee-eeee-eeee-111111111111',
  '99999999-9999-9999-9999-111111111111',
  '$SAMUEL',
  'Samuel Abera',
  '+251911223344',
  'TELEBIRR',
  'TB-DEMO-450001',
  450.00,
  '$PUBLIC/$HAIRCUT_BUCKET/receipts/demo-telebirr-450.jpg',
  'SUBMITTED'
) ON CONFLICT (id) DO UPDATE SET receipt_photo_url = EXCLUDED.receipt_photo_url;
SQL

echo ""
echo "Demo media ready."
echo "  Sample: $PUBLIC/$HAIRCUT_BUCKET/$SAMUEL/demo-low-fade-original.jpg"
echo "  Console: http://localhost:9011  (minioadmin / minioadminpassword)"
