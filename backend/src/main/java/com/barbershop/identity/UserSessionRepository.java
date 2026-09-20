package com.barbershop.identity;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface UserSessionRepository extends JpaRepository<UserSession, UUID> {
    Optional<UserSession> findByRefreshToken(String refreshToken);

    List<UserSession> findByUserIdOrderByCreatedAtDesc(UUID userId);

    @Modifying
    @Transactional
    void deleteByUser_IdAndIdNot(UUID userId, UUID keepSessionId);
}

