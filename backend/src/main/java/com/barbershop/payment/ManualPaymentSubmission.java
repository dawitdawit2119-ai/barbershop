package com.barbershop.payment;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.Customer;
import com.barbershop.identity.User;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "manual_payment_submissions")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class ManualPaymentSubmission {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "appointment_id")
    private Appointment appointment;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @Column(name = "sender_name", nullable = false)
    private String senderName;

    @Column(name = "sender_phone", nullable = false)
    private String senderPhone;

    @Column(name = "payment_method", nullable = false)
    private String paymentMethod; // TELEBIRR, CBE_BIRR, BANK_TRANSFER

    @Column(name = "transaction_reference", nullable = false)
    private String transactionReference;

    @Column(name = "amount_etb", nullable = false)
    private BigDecimal amountEtb;

    @Column(name = "receipt_photo_url")
    private String receiptPhotoUrl;

    @Column(nullable = false)
    private String status; // SUBMITTED, VERIFYING, VERIFIED, REJECTED

    @Column(name = "verifier_notes")
    private String verifierNotes;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "verified_by_user_id")
    private User verifiedByUser;

    @Column(name = "verified_at")
    private ZonedDateTime verifiedAt;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
