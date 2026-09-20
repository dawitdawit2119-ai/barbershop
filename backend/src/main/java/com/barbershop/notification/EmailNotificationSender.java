package com.barbershop.notification;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "notification.provider", havingValue = "email")
@RequiredArgsConstructor
@Slf4j
public class EmailNotificationSender implements NotificationSender {

    private final JavaMailSender mailSender;

    @Value("${notification.email.from:noreply@barbershop.local}")
    private String fromAddress;

    @Override
    public NotificationResult send(NotificationRequest request) {
        if (request.getRecipientEmail() == null || request.getRecipientEmail().isBlank()) {
            return NotificationResult.builder()
                    .success(false)
                    .errorMessage("Recipient email required")
                    .build();
        }

        try {
            SimpleMailMessage message = new SimpleMailMessage();
            message.setFrom(fromAddress);
            message.setTo(request.getRecipientEmail());
            message.setSubject(request.getMessageType());
            message.setText(request.getBody());
            mailSender.send(message);

            return NotificationResult.builder()
                    .success(true)
                    .providerMessageId("email-" + System.currentTimeMillis())
                    .build();
        } catch (Exception ex) {
            log.error("Email send failed for {}: {}", request.getRecipientEmail(), ex.getMessage());
            return NotificationResult.builder()
                    .success(false)
                    .errorMessage(ex.getMessage())
                    .build();
        }
    }
}
