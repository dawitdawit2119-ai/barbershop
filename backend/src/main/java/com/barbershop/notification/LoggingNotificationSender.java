package com.barbershop.notification;

import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

@Component
@Slf4j
public class LoggingNotificationSender implements NotificationSender {

    @Override
    public NotificationResult send(NotificationRequest request) {
        log.info("[NOTIFICATION:{}] {} → {}: {}",
                request.getChannel(),
                request.getMessageType(),
                request.getRecipientPhone(),
                request.getBody());
        return NotificationResult.builder()
                .success(true)
                .providerMessageId("log-" + System.currentTimeMillis())
                .build();
    }
}
