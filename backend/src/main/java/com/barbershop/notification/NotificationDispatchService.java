package com.barbershop.notification;

import com.barbershop.domain.Customer;
import com.barbershop.domain.MarketingRule;
import com.barbershop.domain.NotificationLog;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.repository.NotificationLogRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class NotificationDispatchService {

    private final NotificationLogRepository notificationLogRepository;
    private final NotificationSender notificationSender;
    private final DevicePushTokenRepository devicePushTokenRepository;
    private final UserRepository userRepository;

    @Transactional
    public void sendBookingConfirmation(String phone, String message, UUID customerId) {
        dispatch(phone, null, message, customerId, "BOOKING_CONFIRMATION", "WHATSAPP", null);
    }

    @Transactional
    public void sendWaitlistOffer(String phone, String message, UUID customerId) {
        dispatch(phone, null, message, customerId, "WAITLIST_OFFER", "WHATSAPP", null);
    }

    @Transactional
    public void sendRebookingReminder(String phone, String message, UUID customerId) {
        dispatch(phone, null, message, customerId, "REBOOKING_REMINDER", "SMS", null);
    }

    /** Campaign send: honor channel and stamp marketing_rule_id for analytics. */
    @Transactional
    public NotificationLog sendMarketingCampaign(
            String phone,
            String message,
            UUID customerId,
            String channel,
            UUID marketingRuleId,
            String messageType
    ) {
        String ch = channel != null && !channel.isBlank() ? channel.trim().toUpperCase() : "SMS";
        String type = messageType != null && !messageType.isBlank()
                ? messageType.trim().toUpperCase()
                : "REBOOKING_REMINDER";
        return dispatch(phone, null, message, customerId, type, ch, marketingRuleId);
    }

    @Transactional
    public void sendQueueNext(String phone, String message, UUID customerId) {
        dispatch(phone, null, message, customerId, "QUEUE_YOU_ARE_NEXT", "WHATSAPP", null);
    }

    @Transactional
    public void sendPasswordResetEmail(String email, String message, UUID customerId) {
        dispatch(null, email, message, customerId, "PASSWORD_RESET", "EMAIL", null);
    }

    @Transactional
    public void sendEmailVerification(String email, String message) {
        dispatch(null, email, message, null, "EMAIL_VERIFICATION", "EMAIL", null);
    }

    @Transactional
    public void sendStaffInvite(String email, String message) {
        dispatch(null, email, message, null, "STAFF_INVITE", "EMAIL", null);
    }

    @Transactional
    public NotificationLog sendStaffMessage(
            String phone,
            String message,
            UUID customerId,
            String messageType,
            String channel
    ) {
        return dispatch(phone, null, message, customerId, messageType, channel, null);
    }

    private NotificationLog dispatch(
            String phone,
            String email,
            String message,
            UUID customerId,
            String messageType,
            String channel,
            UUID marketingRuleId
    ) {
        NotificationSender.NotificationResult result = notificationSender.send(
                NotificationSender.NotificationRequest.builder()
                        .recipientPhone(phone)
                        .recipientEmail(email)
                        .channel(channel)
                        .messageType(messageType)
                        .body(message)
                        .customerId(customerId)
                        .build()
        );

        NotificationLog logEntry = NotificationLog.builder()
                .recipientPhone(phone != null ? phone : email)
                .channel(channel)
                .messageType(messageType)
                .payload(message)
                .status(result.isSuccess() ? "SENT" : "FAILED")
                .build();

        if (customerId != null) {
            Customer customer = new Customer();
            customer.setId(customerId);
            logEntry.setCustomer(customer);
        }
        if (marketingRuleId != null) {
            MarketingRule rule = new MarketingRule();
            rule.setId(marketingRuleId);
            logEntry.setMarketingRule(rule);
        }

        notificationLogRepository.save(logEntry);

        if (!result.isSuccess()) {
            log.warn("Notification {} failed: {}", messageType, result.getErrorMessage());
        }

        dispatchPushIfTokens(customerId, message, messageType);
        return logEntry;
    }

    private void dispatchPushIfTokens(UUID customerId, String message, String messageType) {
        if (customerId == null) {
            return;
        }
        List<User> users = userRepository.findByCustomerId(customerId);
        if (users.isEmpty()) {
            return;
        }
        for (User user : users) {
            List<DevicePushToken> tokens = devicePushTokenRepository.findByUserId(user.getId());
            for (DevicePushToken deviceToken : tokens) {
                NotificationSender.NotificationResult pushResult = notificationSender.send(
                        NotificationSender.NotificationRequest.builder()
                                .recipientPhone(deviceToken.getToken())
                                .channel("PUSH")
                                .messageType(messageType)
                                .body(message)
                                .customerId(customerId)
                                .build()
                );

                NotificationLog pushLog = NotificationLog.builder()
                        .recipientPhone(deviceToken.getToken())
                        .channel("PUSH")
                        .messageType(messageType)
                        .payload(message)
                        .status(pushResult.isSuccess() ? "SENT" : "FAILED")
                        .build();
                Customer customer = new Customer();
                customer.setId(customerId);
                pushLog.setCustomer(customer);
                notificationLogRepository.save(pushLog);
            }
        }
    }
}
