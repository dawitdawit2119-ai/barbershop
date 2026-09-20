package com.barbershop.observability;

import io.minio.BucketExistsArgs;
import io.minio.MinioClient;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.actuate.health.Health;
import org.springframework.boot.actuate.health.HealthIndicator;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
public class MinioHealthIndicator implements HealthIndicator {

    private final MinioClient minioClient;

    @Value("${minio.bucket.haircuts:haircut-history}")
    private String haircutBucket;

    @Override
    public Health health() {
        try {
            boolean exists = minioClient.bucketExists(
                    BucketExistsArgs.builder().bucket(haircutBucket).build());
            if (exists) {
                return Health.up().withDetail("bucket", haircutBucket).build();
            }
            return Health.down().withDetail("bucket", haircutBucket).withDetail("reason", "missing").build();
        } catch (Exception ex) {
            return Health.down(ex).withDetail("bucket", haircutBucket).build();
        }
    }
}
