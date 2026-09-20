package com.barbershop.service;

import com.barbershop.queue.QueueSnapshotDto;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Supplier;

/**
 * Soft-fail Redis cache for live queue snapshots.
 * Postgres remains authoritative; Redis is never required for correctness.
 *
 * Flow: Postgres → Queue state → Redis (cache) → WebSocket → Clients
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class RedisLiveShopCache {

    private static final Duration SNAPSHOT_TTL = Duration.ofMinutes(5);
    private static final AtomicLong LOCAL_SEQUENCE = new AtomicLong();

    private final ObjectProvider<StringRedisTemplate> redisTemplateProvider;
    private final ObjectMapper objectMapper;

    public void setQueueCount(UUID branchId, int count) {
        withRedis(redis -> {
            redis.opsForValue().set(countKey(branchId), String.valueOf(count), SNAPSHOT_TTL);
            return Boolean.TRUE;
        });
    }

    public Optional<Integer> getQueueCount(UUID branchId) {
        return withRedis(redis -> {
            String value = redis.opsForValue().get(countKey(branchId));
            return value == null ? Optional.<Integer>empty() : Optional.of(Integer.parseInt(value));
        }).orElseGet(Optional::empty);
    }

    public void putSnapshot(QueueSnapshotDto snapshot) {
        withRedis(redis -> {
            String json = objectMapper.writeValueAsString(snapshot);
            redis.opsForValue().set(snapshotKey(snapshot.getBranchId()), json, SNAPSHOT_TTL);
            redis.opsForValue().set(
                    countKey(snapshot.getBranchId()),
                    String.valueOf(snapshot.getCount()),
                    SNAPSHOT_TTL);
            return null;
        });
    }

    /**
     * Cached snapshot if present; otherwise load from Postgres via {@code loader}
     * and best-effort repopulate Redis (rebuild after Redis restart / miss).
     */
    public QueueSnapshotDto getOrRebuild(UUID branchId, Supplier<QueueSnapshotDto> loader) {
        Optional<QueueSnapshotDto> cached = getSnapshot(branchId);
        if (cached.isPresent()) {
            return cached.get();
        }
        QueueSnapshotDto fresh = loader.get();
        putSnapshot(fresh);
        return fresh;
    }

    public Optional<QueueSnapshotDto> getSnapshot(UUID branchId) {
        return withRedis(redis -> {
            String json = redis.opsForValue().get(snapshotKey(branchId));
            if (json == null || json.isBlank()) {
                return Optional.<QueueSnapshotDto>empty();
            }
            return Optional.of(objectMapper.readValue(json, new TypeReference<QueueSnapshotDto>() {}));
        }).orElseGet(Optional::empty);
    }

    public long nextSequence(UUID branchId) {
        Optional<Long> fromRedis = withRedis(redis -> {
            Long value = redis.opsForValue().increment(sequenceKey(branchId));
            if (value != null) {
                redis.expire(sequenceKey(branchId), Duration.ofDays(7));
            }
            return value;
        });
        return fromRedis.orElseGet(LOCAL_SEQUENCE::incrementAndGet);
    }

    public void evict(UUID branchId) {
        withRedis(redis -> {
            redis.delete(List.of(countKey(branchId), snapshotKey(branchId)));
            return null;
        });
    }

    private <T> Optional<T> withRedis(RedisCallback<T> callback) {
        StringRedisTemplate redis = redisTemplateProvider.getIfAvailable();
        if (redis == null) {
            return Optional.empty();
        }
        try {
            return Optional.ofNullable(callback.run(redis));
        } catch (Exception ex) {
            log.debug("Redis soft-fail: {}", ex.getMessage());
            return Optional.empty();
        }
    }

    @FunctionalInterface
    private interface RedisCallback<T> {
        T run(StringRedisTemplate redis) throws Exception;
    }

    private String countKey(UUID branchId) {
        return "queue:count:" + branchId;
    }

    private String snapshotKey(UUID branchId) {
        return "queue:snapshot:" + branchId;
    }

    private String sequenceKey(UUID branchId) {
        return "queue:seq:" + branchId;
    }
}
