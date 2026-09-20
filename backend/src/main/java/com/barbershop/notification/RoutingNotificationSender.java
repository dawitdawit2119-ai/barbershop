package com.barbershop.notification;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Component;

@Component
@Primary
public class RoutingNotificationSender implements NotificationSender {

    private final LoggingNotificationSender loggingNotificationSender;
    private final EmailNotificationSender emailNotificationSender;

    public RoutingNotificationSender(
            LoggingNotificationSender loggingNotificationSender,
            @Autowired(required = false) EmailNotificationSender emailNotificationSender) {
        this.loggingNotificationSender = loggingNotificationSender;
        this.emailNotificationSender = emailNotificationSender;
    }

    @Override
    public NotificationResult send(NotificationRequest request) {
        String channel = request.getChannel() != null ? request.getChannel().toUpperCase() : "SMS";
        if ("EMAIL".equals(channel) && emailNotificationSender != null) {
            return emailNotificationSender.send(request);
        }
        return loggingNotificationSender.send(request);
    }
}
