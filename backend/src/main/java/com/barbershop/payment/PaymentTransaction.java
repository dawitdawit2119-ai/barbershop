package com.barbershop.payment;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.PosOrder;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "payment_transactions")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PaymentTransaction {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "appointment_id")
    private Appointment appointment;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "pos_order_id")
    private PosOrder posOrder;

    @Column(name = "tx_ref", nullable = false, unique = true)
    private String txRef;

    @Column(nullable = false)
    private String provider; // CHAPA, TELEBIRR, CASH

    @Column(name = "amount_etb", nullable = false)
    private BigDecimal amountEtb;

    @Column(nullable = false)
    private String status; // PENDING, SUCCESS, FAILED, REFUNDED

    @Column(name = "raw_response")
    private String rawResponse;

    @Column(name = "idempotency_key", unique = true)
    private String idempotencyKey;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
