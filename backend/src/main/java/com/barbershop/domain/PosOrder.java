package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "pos_orders")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PosOrder {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "branch_id")
    private Branch branch;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "customer_id")
    private Customer customer;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "barber_id")
    private Barber barber;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "appointment_id")
    private Appointment appointment;

    /** Client-generated idempotency key (see V49). Null for server-initiated orders. */
    @Column(name = "client_operation_id")
    private UUID clientOperationId;

    @Column(name = "subtotal_etb", nullable = false)
    private BigDecimal subtotalEtb;

    @Column(name = "discount_etb")
    private BigDecimal discountEtb;

    @Column(name = "tip_etb")
    private BigDecimal tipEtb;

    @Column(name = "tax_etb")
    @Builder.Default
    private BigDecimal taxEtb = BigDecimal.ZERO;

    @Column(name = "total_etb", nullable = false)
    private BigDecimal totalEtb;

    @Column(name = "payment_method", nullable = false)
    private String paymentMethod; // TELEBIRR, CBE_BIRR, M_PESA, CASH, BANK

    @Column(nullable = false)
    private String status; // PAID, REFUNDED

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
