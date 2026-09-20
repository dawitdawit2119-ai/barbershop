package com.barbershop.offline;

import com.barbershop.payment.TenderLine;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.AppointmentService;
import com.barbershop.service.QueueService;
import com.barbershop.service.ServiceCompletionService;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;

/**
 * Idempotent offline sync:
 * operationId already processed? → return previous result
 * else process → save operation → return result
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class OfflineSyncService {

    private final OfflineOperationRepository offlineOperationRepository;
    private final AppointmentService appointmentService;
    private final QueueService queueService;
    private final ServiceCompletionService serviceCompletionService;
    private final ObjectMapper objectMapper;

    @Data
    public static class OfflineOperationRequest {
        private UUID operationId;
        private String deviceId;
        private UUID userId;
        private ZonedDateTime timestamp;
        private String operationType;
        private Map<String, Object> payload;
    }

    @Data
    @Builder
    public static class OfflineOperationResponse {
        private UUID operationId;
        private String operationType;
        private String status;
        private boolean replayed;
        private Object result;
        private String error;
        private ZonedDateTime processedAt;
    }

    @Transactional
    public OfflineOperationResponse apply(AuthenticatedUser user, OfflineOperationRequest request) {
        validate(request);

        UUID operationId = request.getOperationId();
        var existing = offlineOperationRepository.findById(operationId);
        if (existing.isPresent()) {
            return toResponse(existing.get(), true);
        }

        String type = normalizeType(request.getOperationType());
        String payloadJson = writeJson(request.getPayload() != null ? request.getPayload() : Map.of());

        try {
            Object result = dispatch(user, type, request.getPayload() != null ? request.getPayload() : Map.of());
            String resultJson = writeJson(result);

            OfflineOperation saved = offlineOperationRepository.save(OfflineOperation.builder()
                    .operationId(operationId)
                    .deviceId(request.getDeviceId().trim())
                    .userId(user.getUserId())
                    .organizationId(user.getOrganizationId())
                    .clientTimestamp(request.getTimestamp() != null ? request.getTimestamp() : ZonedDateTime.now())
                    .operationType(type)
                    .payloadJson(payloadJson)
                    .status("APPLIED")
                    .resultJson(resultJson)
                    .processedAt(ZonedDateTime.now())
                    .build());

            return toResponse(saved, false);
        } catch (DataIntegrityViolationException race) {
            // Concurrent insert of same operationId — return winner's result.
            return offlineOperationRepository.findById(operationId)
                    .map(op -> toResponse(op, true))
                    .orElseThrow(() -> race);
        } catch (IllegalArgumentException | IllegalStateException ex) {
            OfflineOperation failed = offlineOperationRepository.save(OfflineOperation.builder()
                    .operationId(operationId)
                    .deviceId(request.getDeviceId().trim())
                    .userId(user.getUserId())
                    .organizationId(user.getOrganizationId())
                    .clientTimestamp(request.getTimestamp() != null ? request.getTimestamp() : ZonedDateTime.now())
                    .operationType(type)
                    .payloadJson(payloadJson)
                    .status("FAILED")
                    .errorMessage(ex.getMessage())
                    .processedAt(ZonedDateTime.now())
                    .build());
            return toResponse(failed, false);
        }
    }

    @Transactional
    public List<OfflineOperationResponse> applyBatch(AuthenticatedUser user, List<OfflineOperationRequest> requests) {
        return requests.stream().map(r -> apply(user, r)).toList();
    }

    private Object dispatch(AuthenticatedUser user, String type, Map<String, Object> payload) {
        return switch (type) {
            case "UPDATE_STATUS" -> {
                UUID appointmentId = requireUuid(payload, "appointmentId");
                String status = requireText(payload, "status");
                yield appointmentService.updateStatus(appointmentId, status);
            }
            case "UPDATE_QUEUE" -> {
                UUID queueId = requireUuid(payload, "queueId");
                String status = requireText(payload, "status");
                yield queueService.updateStatus(queueId, status);
            }
            case "COMPLETE_SERVICE" -> {
                UUID appointmentId = requireUuid(payload, "appointmentId");
                ServiceCompletionService.CompleteServiceRequest req =
                        ServiceCompletionService.CompleteServiceRequest.builder()
                                .paymentMethod(textOr(payload, "paymentMethod", "CASH"))
                                .tip(decimalOr(payload, "tip", BigDecimal.ZERO))
                                .discount(decimalOr(payload, "discount", BigDecimal.ZERO))
                                .loyaltyPointsToRedeem(intOr(payload, "loyaltyPointsToRedeem", 0))
                                .guardSides(textOrNull(payload, "guardSides"))
                                .neckline(textOrNull(payload, "neckline"))
                                .beardNotes(textOrNull(payload, "beardNotes"))
                                .customNotes(textOrNull(payload, "customNotes"))
                                .tenders(parseTenders(payload.get("tenders")))
                                .build();
                yield serviceCompletionService.completeAppointment(appointmentId, req);
            }
            default -> throw new IllegalArgumentException("Unsupported operationType: " + type);
        };
    }

    private void validate(OfflineOperationRequest request) {
        if (request.getOperationId() == null) {
            throw new IllegalArgumentException("operationId is required");
        }
        if (request.getDeviceId() == null || request.getDeviceId().isBlank()) {
            throw new IllegalArgumentException("deviceId is required");
        }
        if (request.getOperationType() == null || request.getOperationType().isBlank()) {
            throw new IllegalArgumentException("operationType is required");
        }
    }

    private String normalizeType(String raw) {
        return raw.trim().toUpperCase(Locale.ROOT).replace('-', '_');
    }

    private OfflineOperationResponse toResponse(OfflineOperation op, boolean replayed) {
        Object result = null;
        if (op.getResultJson() != null && !op.getResultJson().isBlank()) {
            try {
                result = objectMapper.readValue(op.getResultJson(), Object.class);
            } catch (Exception ex) {
                result = op.getResultJson();
            }
        }
        return OfflineOperationResponse.builder()
                .operationId(op.getOperationId())
                .operationType(op.getOperationType())
                .status(op.getStatus())
                .replayed(replayed)
                .result(result)
                .error(op.getErrorMessage())
                .processedAt(op.getProcessedAt())
                .build();
    }

    private String writeJson(Object value) {
        try {
            return objectMapper.writeValueAsString(value);
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to serialize offline payload/result", ex);
        }
    }

    private UUID requireUuid(Map<String, Object> payload, String key) {
        Object raw = payload.get(key);
        if (raw == null) {
            throw new IllegalArgumentException(key + " is required");
        }
        return UUID.fromString(raw.toString());
    }

    private String requireText(Map<String, Object> payload, String key) {
        Object raw = payload.get(key);
        if (raw == null || raw.toString().isBlank()) {
            throw new IllegalArgumentException(key + " is required");
        }
        return raw.toString().trim();
    }

    private String textOr(Map<String, Object> payload, String key, String fallback) {
        Object raw = payload.get(key);
        if (raw == null || raw.toString().isBlank()) return fallback;
        return raw.toString().trim();
    }

    private String textOrNull(Map<String, Object> payload, String key) {
        Object raw = payload.get(key);
        if (raw == null || raw.toString().isBlank()) return null;
        return raw.toString().trim();
    }

    private BigDecimal decimalOr(Map<String, Object> payload, String key, BigDecimal fallback) {
        Object raw = payload.get(key);
        if (raw == null) return fallback;
        try {
            return new BigDecimal(raw.toString());
        } catch (Exception ex) {
            return fallback;
        }
    }

    private int intOr(Map<String, Object> payload, String key, int fallback) {
        Object raw = payload.get(key);
        if (raw == null) return fallback;
        try {
            return Integer.parseInt(raw.toString());
        } catch (Exception ex) {
            return fallback;
        }
    }

    @SuppressWarnings("unchecked")
    private List<TenderLine> parseTenders(Object raw) {
        if (raw == null) return null;
        try {
            JsonNode node = objectMapper.valueToTree(raw);
            return objectMapper.convertValue(node, new TypeReference<List<TenderLine>>() {});
        } catch (Exception ex) {
            log.warn("Ignoring invalid tenders in offline payload: {}", ex.getMessage());
            return null;
        }
    }
}
