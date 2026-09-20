package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "notification_logs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class NotificationLog {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @Column(name = "recipient_phone", nullable = false)
    private String recipientPhone;

    @Column(nullable = false)
    private String channel; // WHATSAPP, SMS, PUSH

    @Column(name = "message_type", nullable = false)
    private String messageType; // BOOKING_CONFIRMATION, QUEUE_YOU_ARE_NEXT, REBOOKING_REMINDER

    @Column(nullable = false)
    private String payload;

    @Column(nullable = false)
    private String status; // SENT, DELIVERED, FAILED

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "marketing_rule_id")
    private MarketingRule marketingRule;

    @Column(name = "sent_at", insertable = false, updatable = false)
    private ZonedDateTime sentAt;
}
