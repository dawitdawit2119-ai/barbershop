package com.barbershop.identity;

import com.barbershop.service.MinioMediaService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.core.annotation.Order;
import org.springframework.core.io.Resource;
import org.springframework.core.io.support.PathMatchingResourcePatternResolver;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.io.InputStream;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Backend-owned demo media seed.
 * On ApplicationReady: reads classpath {@code demo-media/*}, uploads through
 * {@link MinioMediaService} into MinIO, then writes public URLs onto demo rows
 * (haircut passport, style catalog, Telebirr receipt). Idempotent.
 */
@Component
@RequiredArgsConstructor
@Slf4j
@Order(100)
public class DemoMediaSeeder {

    private static final UUID SAMUEL_ID = UUID.fromString("77777777-7777-7777-7777-111111111111");
    private static final UUID HISTORY_LOW_FADE = UUID.fromString("77777777-7777-7777-7777-222222222222");
    private static final UUID HISTORY_BEARD = UUID.fromString("77777777-7777-7777-7777-333333333333");
    private static final UUID HISTORY_VIP = UUID.fromString("77777777-7777-7777-7777-444444444444");
    private static final UUID DAWIT_ID = UUID.fromString("44444444-4444-4444-4444-111111111111");
    private static final UUID ABEL_ID = UUID.fromString("44444444-4444-4444-4444-222222222222");
    private static final UUID YONATAN_ID = UUID.fromString("44444444-4444-4444-4444-333333333333");
    private static final UUID APPT_COMPLETED = UUID.fromString("99999999-9999-9999-9999-222222222222");
    private static final UUID APPT_BOOKED = UUID.fromString("99999999-9999-9999-9999-111111111111");
    private static final UUID RECEIPT_ID = UUID.fromString("eeeeeeee-eeee-eeee-eeee-111111111111");

    private final MinioMediaService minioMediaService;
    private final JdbcTemplate jdbc;

    @Value("${minio.demo-seed-enabled:true}")
    private boolean enabled;

    @EventListener(ApplicationReadyEvent.class)
    public void seedDemoMedia() {
        if (!enabled) {
            log.info("Demo MinIO media seed disabled (minio.demo-seed-enabled=false)");
            return;
        }

        try {
            Map<String, byte[]> assets = loadClasspathAssets();
            if (assets.isEmpty()) {
                log.warn("No classpath:demo-media/* assets — skip MinIO demo seed");
                return;
            }

            minioMediaService.ensurePublicRead(minioMediaService.getHaircutBucket());
            minioMediaService.ensurePublicRead(minioMediaService.getPortfolioBucket());

            seedCustomerPassport();
            seedHaircutPhotos(assets);
            seedStyleCatalog(assets);
            seedPortfolios(assets);
            seedReceiptPayment(assets);

            log.info("Demo media seeded via backend → MinIO ({} assets)", assets.size());
        } catch (Exception e) {
            log.warn("Demo MinIO media seed failed: {}", e.getMessage(), e);
        }
    }

    private Map<String, byte[]> loadClasspathAssets() throws Exception {
        Map<String, byte[]> assets = new LinkedHashMap<>();
        PathMatchingResourcePatternResolver resolver = new PathMatchingResourcePatternResolver();
        for (Resource resource : resolver.getResources("classpath*:demo-media/*")) {
            if (!resource.isReadable() || resource.getFilename() == null) continue;
            try (InputStream in = resource.getInputStream()) {
                assets.put(resource.getFilename(), in.readAllBytes());
            }
        }
        return assets;
    }

    private void seedCustomerPassport() {
        if (!columnExists("customers", "face_shape")) return;
        jdbc.update("""
                UPDATE customers
                SET face_shape = COALESCE(face_shape, 'oval'),
                    hair_type = COALESCE(hair_type, 'wavy'),
                    preferred_style = COALESCE(preferred_style, 'Low Fade + Textured Crop'),
                    maintenance_level = COALESCE(maintenance_level, 'MEDIUM')
                WHERE id = ?
                """, SAMUEL_ID);
    }

    private void seedHaircutPhotos(Map<String, byte[]> assets) throws Exception {
        String lowFadeUrl = upload(minioMediaService.getHaircutBucket(),
                SAMUEL_ID + "/demo-low-fade-original.jpg", assets, "haircut-low-fade.jpg");
        String beardUrl = upload(minioMediaService.getHaircutBucket(),
                SAMUEL_ID + "/demo-beard-trim-original.jpg", assets, "haircut-beard-trim.jpg");
        String vipUrl = upload(minioMediaService.getHaircutBucket(),
                SAMUEL_ID + "/demo-vip-groom-original.jpg", assets, "haircut-vip-groom.jpg");

        ensureHistory(HISTORY_LOW_FADE, DAWIT_ID, null,
                "Low Fade + Beard Trim", "#1 sides", "Natural neckline",
                "Light beard trim line", "Keep beard line natural");
        ensureHistory(HISTORY_BEARD, ABEL_ID, null,
                "Beard Trim & Sculpt", null, null,
                "Sharp cheek line, soft neck", "Keep mustache fuller");
        ensureHistory(HISTORY_VIP, YONATAN_ID, APPT_COMPLETED,
                "Full VIP Grooming Package", "#0.5 skin sides", "Squared neckline",
                "Full beard sculpt", "Photo for passport — VIP package");

        replacePhotos(HISTORY_LOW_FADE, List.of(lowFadeUrl));
        replacePhotos(HISTORY_BEARD, List.of(beardUrl));
        replacePhotos(HISTORY_VIP, List.of(vipUrl));
    }

    private void ensureHistory(
            UUID historyId,
            UUID barberId,
            UUID appointmentId,
            String serviceName,
            String guardSides,
            String neckline,
            String beardNotes,
            String customNotes
    ) {
        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM customer_haircut_history WHERE id = ?", Integer.class, historyId);
        if (count != null && count > 0) {
            jdbc.update("""
                    UPDATE customer_haircut_history
                    SET barber_id = ?, appointment_id = COALESCE(?, appointment_id),
                        service_name = ?, guard_sides = ?, neckline = ?,
                        beard_notes = ?, custom_notes = ?
                    WHERE id = ?
                    """, barberId, appointmentId, serviceName, guardSides, neckline, beardNotes, customNotes, historyId);
            return;
        }
        jdbc.update("""
                INSERT INTO customer_haircut_history
                  (id, customer_id, barber_id, appointment_id, service_name, guard_sides, neckline, beard_notes, custom_notes)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """, historyId, SAMUEL_ID, barberId, appointmentId, serviceName, guardSides, neckline, beardNotes, customNotes);
    }

    private void replacePhotos(UUID historyId, List<String> urls) {
        jdbc.update("DELETE FROM customer_haircut_photos WHERE history_id = ?", historyId);
        for (String url : urls) {
            jdbc.update(
                    "INSERT INTO customer_haircut_photos (history_id, photo_url) VALUES (?, ?)",
                    historyId,
                    url
            );
        }
    }

    private void seedStyleCatalog(Map<String, byte[]> assets) throws Exception {
        if (!tableExists("style_catalog")) {
            log.warn("style_catalog missing — skipping style images");
            return;
        }

        Map<String, String> styleFiles = Map.of(
                "Low Fade + Textured Crop", "style-low-fade-crop.jpg",
                "Mid Fade + Clean Crop", "style-mid-fade.jpg",
                "Taper Fade + Curly Top", "style-taper-curly.jpg",
                "High Fade + Quiff", "style-high-fade-quiff.jpg",
                "Skin Fade + Beard Lineup", "style-skin-fade.jpg",
                "Buzz Cut + Soft Taper", "style-buzz-taper.jpg"
        );

        for (Map.Entry<String, String> entry : styleFiles.entrySet()) {
            String key = "styles/" + slugify(entry.getKey()) + ".jpg";
            String url = upload(minioMediaService.getHaircutBucket(), key, assets, entry.getValue());
            jdbc.update("UPDATE style_catalog SET image_url = ? WHERE style_name = ?", url, entry.getKey());
        }
    }

    private void seedPortfolios(Map<String, byte[]> assets) throws Exception {
        upload(minioMediaService.getPortfolioBucket(), DAWIT_ID + "/look-1.jpg", assets, "portfolio-dawit-1.jpg");
        upload(minioMediaService.getPortfolioBucket(), DAWIT_ID + "/look-2.jpg", assets, "portfolio-dawit-2.jpg");
        upload(minioMediaService.getPortfolioBucket(), ABEL_ID + "/look-1.jpg", assets, "portfolio-abel-1.jpg");
    }

    private void seedReceiptPayment(Map<String, byte[]> assets) throws Exception {
        String receiptUrl = upload(
                minioMediaService.getHaircutBucket(),
                "receipts/demo-telebirr-450.jpg",
                assets,
                "receipt-telebirr.jpg"
        );

        Integer count = jdbc.queryForObject(
                "SELECT COUNT(*) FROM manual_payment_submissions WHERE id = ? OR transaction_reference = ?",
                Integer.class, RECEIPT_ID, "TB-DEMO-450001");
        if (count != null && count > 0) {
            jdbc.update("""
                    UPDATE manual_payment_submissions
                    SET receipt_photo_url = ?, customer_id = ?, status = COALESCE(status, 'SUBMITTED')
                    WHERE id = ? OR transaction_reference = ?
                    """, receiptUrl, SAMUEL_ID, RECEIPT_ID, "TB-DEMO-450001");
            return;
        }

        jdbc.update("""
                INSERT INTO manual_payment_submissions
                  (id, appointment_id, customer_id, sender_name, sender_phone, payment_method,
                   transaction_reference, amount_etb, receipt_photo_url, status)
                VALUES (?, ?, ?, 'Samuel Abera', '+251911223344', 'TELEBIRR',
                        'TB-DEMO-450001', 450.00, ?, 'SUBMITTED')
                """, RECEIPT_ID, APPT_BOOKED, SAMUEL_ID, receiptUrl);
    }

    private String upload(String bucket, String objectKey, Map<String, byte[]> assets, String fileName)
            throws Exception {
        byte[] bytes = assets.get(fileName);
        if (bytes == null) {
            throw new IllegalStateException("Missing demo asset: " + fileName);
        }
        return minioMediaService.putBytes(bucket, objectKey, bytes, "image/jpeg");
    }

    private boolean tableExists(String table) {
        Integer n = jdbc.queryForObject("""
                SELECT COUNT(*) FROM information_schema.tables
                WHERE table_schema = 'public' AND table_name = ?
                """, Integer.class, table);
        return n != null && n > 0;
    }

    private boolean columnExists(String table, String column) {
        Integer n = jdbc.queryForObject("""
                SELECT COUNT(*) FROM information_schema.columns
                WHERE table_schema = 'public' AND table_name = ? AND column_name = ?
                """, Integer.class, table, column);
        return n != null && n > 0;
    }

    private static String slugify(String value) {
        return value.toLowerCase().replaceAll("[^a-z0-9]+", "-").replaceAll("^-|-$", "");
    }
}
