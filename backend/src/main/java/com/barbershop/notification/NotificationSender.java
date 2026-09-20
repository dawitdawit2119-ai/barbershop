package com.barbershop.notification;

import lombok.Builder;
import lombok.Data;

import java.util.UUID;

public interface NotificationSender {

    @Data
    @Builder
    class NotificationRequest {
        private String recipientPhone;
        private String recipientEmail;
        private String channel;
        private String messageType;
        private String body;
        private UUID customerId;
    }

    @Data
    @Builder
    class NotificationResult {
        private boolean success;
        private String providerMessageId;
        private String errorMessage;
    }

    NotificationResult send(NotificationRequest request);
}
