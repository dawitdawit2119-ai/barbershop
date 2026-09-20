package com.barbershop.identity;

import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SessionService {

    private final UserSessionRepository sessionRepository;

    @Data
    @Builder
    public static class SessionSummary {
        private UUID id;
        private String deviceLabel;
        private String userAgent;
        private ZonedDateTime expiresAt;
        private ZonedDateTime lastUsedAt;
        private ZonedDateTime createdAt;
    }

    @Transactional(readOnly = true)
    public List<SessionSummary> listSessions(UUID userId) {
        return sessionRepository.findByUserIdOrderByCreatedAtDesc(userId).stream()
                .map(s -> SessionSummary.builder()
                        .id(s.getId())
                        .deviceLabel(s.getDeviceLabel())
                        .userAgent(s.getUserAgent())
                        .expiresAt(s.getExpiresAt())
                        .lastUsedAt(s.getLastUsedAt())
                        .createdAt(s.getCreatedAt())
                        .build())
                .toList();
    }

    @Transactional
    public void revokeSession(UUID userId, UUID sessionId) {
        sessionRepository.findById(sessionId).ifPresent(session -> {
            if (!session.getUser().getId().equals(userId)) {
                throw new IllegalArgumentException("Session not found");
            }
            sessionRepository.delete(session);
        });
    }

    @Transactional
    public void revokeAllExcept(UUID userId, UUID keepSessionId) {
        sessionRepository.deleteByUser_IdAndIdNot(userId, keepSessionId);
    }
}
