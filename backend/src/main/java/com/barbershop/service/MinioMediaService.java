package com.barbershop.service;

import com.barbershop.media.ImageResizer;
import io.minio.*;
import io.minio.errors.ErrorResponseException;
import io.minio.http.Method;
import io.minio.messages.Item;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.web.multipart.MultipartFile;

import jakarta.annotation.PostConstruct;
import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

@Service
@RequiredArgsConstructor
@Slf4j
public class MinioMediaService {

    private static final long MAX_FILE_BYTES = 5 * 1024 * 1024;

    private final MinioClient minioClient;

    @Value("${minio.bucket.haircuts:haircut-history}")
    private String haircutBucket;

    @Value("${minio.bucket.portfolios:barber-portfolios}")
    private String portfolioBucket;

    @Value("${minio.public-endpoint:${minio.endpoint}}")
    private String publicEndpoint;

    @Data
    @Builder
    public static class UploadResult {
        private String originalUrl;
        private String mediumUrl;
        private String thumbnailUrl;
        private String objectKey;
    }

    @PostConstruct
    public void initBuckets() {
        try {
            ensureBucketExists(haircutBucket);
            ensureBucketExists(portfolioBucket);
            ensurePublicRead(haircutBucket);
            ensurePublicRead(portfolioBucket);
        } catch (Exception e) {
            log.warn("MinIO bucket initialization failed (MinIO service might not be running yet): {}", e.getMessage());
        }
    }

    public String getHaircutBucket() {
        return haircutBucket;
    }

    public String getPortfolioBucket() {
        return portfolioBucket;
    }

    private void ensureBucketExists(String bucketName) throws Exception {
        boolean found = minioClient.bucketExists(BucketExistsArgs.builder().bucket(bucketName).build());
        if (!found) {
            minioClient.makeBucket(MakeBucketArgs.builder().bucket(bucketName).build());
            log.info("Created MinIO bucket: {}", bucketName);
        }
    }

    /** Allows demo/local clients to load objects via stable public URLs (not 7-day presigns). */
    public void ensurePublicRead(String bucketName) throws Exception {
        ensureBucketExists(bucketName);
        String policy = """
                {
                  "Version": "2012-10-17",
                  "Statement": [{
                    "Effect": "Allow",
                    "Principal": {"AWS": ["*"]},
                    "Action": ["s3:GetObject"],
                    "Resource": ["arn:aws:s3:::%s/*"]
                  }]
                }
                """.formatted(bucketName);
        minioClient.setBucketPolicy(
                SetBucketPolicyArgs.builder().bucket(bucketName).config(policy).build()
        );
    }

    public boolean objectExists(String bucket, String objectKey) {
        try {
            minioClient.statObject(StatObjectArgs.builder().bucket(bucket).object(objectKey).build());
            return true;
        } catch (ErrorResponseException e) {
            if ("NoSuchKey".equals(e.errorResponse().code()) || "NoSuchObject".equals(e.errorResponse().code())) {
                return false;
            }
            log.debug("statObject {}:{} -> {}", bucket, objectKey, e.getMessage());
            return false;
        } catch (Exception e) {
            return false;
        }
    }

    public String putBytes(String bucket, String objectKey, byte[] bytes, String contentType) throws Exception {
        ensureBucketExists(bucket);
        putObject(bucket, objectKey, bytes, contentType);
        return publicUrl(bucket, objectKey);
    }

    public String publicUrl(String bucket, String objectKey) {
        String base = publicEndpoint.endsWith("/") ? publicEndpoint.substring(0, publicEndpoint.length() - 1) : publicEndpoint;
        return base + "/" + bucket + "/" + objectKey;
    }

    public UploadResult uploadHaircutPhoto(UUID customerId, MultipartFile file) throws Exception {
        validateFile(file);
        ensureBucketExists(haircutBucket);

        byte[] originalBytes = file.getBytes();
        String baseKey = customerId + "/" + UUID.randomUUID();
        String originalKey = baseKey + "-original.jpg";
        String mediumKey = baseKey + "-medium.jpg";
        String thumbKey = baseKey + "-thumb.jpg";

        putObject(haircutBucket, originalKey, originalBytes, "image/jpeg");

        byte[] mediumBytes = ImageResizer.createThumbnail(originalBytes, 800);
        byte[] thumbBytes = ImageResizer.createThumbnail(originalBytes, 300);
        putObject(haircutBucket, mediumKey, mediumBytes, "image/jpeg");
        putObject(haircutBucket, thumbKey, thumbBytes, "image/jpeg");

        return UploadResult.builder()
                .objectKey(originalKey)
                .originalUrl(publicUrl(haircutBucket, originalKey))
                .mediumUrl(publicUrl(haircutBucket, mediumKey))
                .thumbnailUrl(publicUrl(haircutBucket, thumbKey))
                .build();
    }

    public UploadResult uploadPortfolioPhoto(UUID barberId, MultipartFile file) throws Exception {
        validateFile(file);
        ensureBucketExists(portfolioBucket);
        ensurePublicRead(portfolioBucket);

        byte[] originalBytes = file.getBytes();
        String objectKey = barberId + "/" + UUID.randomUUID() + ".jpg";
        putObject(portfolioBucket, objectKey, originalBytes, "image/jpeg");
        byte[] thumbBytes = ImageResizer.createThumbnail(originalBytes, 400);
        String thumbKey = barberId + "/" + UUID.randomUUID() + "-thumb.jpg";
        putObject(portfolioBucket, thumbKey, thumbBytes, "image/jpeg");

        return UploadResult.builder()
                .objectKey(objectKey)
                .originalUrl(publicUrl(portfolioBucket, objectKey))
                .mediumUrl(publicUrl(portfolioBucket, objectKey))
                .thumbnailUrl(publicUrl(portfolioBucket, thumbKey))
                .build();
    }

    public List<Map<String, String>> listPortfolioPhotos(UUID barberId) throws Exception {
        ensureBucketExists(portfolioBucket);
        String prefix = barberId + "/";
        List<Map<String, String>> items = new ArrayList<>();
        Iterable<Result<Item>> results = minioClient.listObjects(
                ListObjectsArgs.builder().bucket(portfolioBucket).prefix(prefix).recursive(true).build());
        for (Result<Item> result : results) {
            Item item = result.get();
            String key = item.objectName();
            if (key == null || key.endsWith("-thumb.jpg")) continue;
            items.add(Map.of(
                    "objectKey", key,
                    "url", publicUrl(portfolioBucket, key)
            ));
        }
        return items;
    }

    public void deletePortfolioPhoto(UUID barberId, String objectKey) throws Exception {
        if (objectKey == null || !objectKey.startsWith(barberId + "/")) {
            throw new IllegalArgumentException("Invalid portfolio object");
        }
        minioClient.removeObject(RemoveObjectArgs.builder().bucket(portfolioBucket).object(objectKey).build());
    }

    private void validateFile(MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new IllegalArgumentException("File is required");
        }
        if (file.getSize() > MAX_FILE_BYTES) {
            throw new IllegalArgumentException("File exceeds 5MB limit");
        }
        String contentType = file.getContentType();
        if (contentType == null || !contentType.startsWith("image/")) {
            throw new IllegalArgumentException("Only image uploads are allowed");
        }
    }

    private void putObject(String bucket, String objectName, byte[] bytes, String contentType) throws Exception {
        try (InputStream is = new ByteArrayInputStream(bytes)) {
            minioClient.putObject(
                    PutObjectArgs.builder()
                            .bucket(bucket)
                            .object(objectName)
                            .stream(is, bytes.length, -1)
                            .contentType(contentType)
                            .build()
            );
        }
    }

    public String getPresignedUrl(String bucketName, String objectName) throws Exception {
        return minioClient.getPresignedObjectUrl(
                GetPresignedObjectUrlArgs.builder()
                        .method(Method.GET)
                        .bucket(bucketName)
                        .object(objectName)
                        .expiry(7, TimeUnit.DAYS)
                        .build()
        );
    }
}
