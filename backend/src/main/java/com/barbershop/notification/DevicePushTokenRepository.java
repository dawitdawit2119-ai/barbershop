package com.barbershop.notification;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface DevicePushTokenRepository extends JpaRepository<DevicePushToken, UUID> {
    Optional<DevicePushToken> findByToken(String token);

    List<DevicePushToken> findByUserId(UUID userId);

    @Modifying
    @Transactional
    void deleteByUserId(UUID userId);

    @Modifying
    @Transactional
    void deleteByUserIdAndToken(UUID userId, String token);
}

