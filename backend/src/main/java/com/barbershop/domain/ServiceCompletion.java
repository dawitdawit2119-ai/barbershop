package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "service_completions")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class ServiceCompletion {

    @Id
    @Column(name = "appointment_id")
    private UUID appointmentId;

    @Column(name = "pos_order_id", nullable = false)
    private UUID posOrderId;

    @Column(name = "haircut_history_id")
    private UUID haircutHistoryId;

    @Column(name = "commission_etb", nullable = false)
    private BigDecimal commissionEtb;

    @Column(name = "subtotal_etb", nullable = false)
    private BigDecimal subtotalEtb;

    @Column(name = "discount_etb", nullable = false)
    private BigDecimal discountEtb;

    @Column(name = "tip_etb", nullable = false)
    private BigDecimal tipEtb;

    @Column(name = "total_etb", nullable = false)
    private BigDecimal totalEtb;

    @Column(name = "payment_method", nullable = false)
    private String paymentMethod;

    @Column(name = "loyalty_points_earned", nullable = false)
    private Integer loyaltyPointsEarned;

    @Column(name = "loyalty_points_redeemed", nullable = false)
    private Integer loyaltyPointsRedeemed;

    @Column(name = "loyalty_discount_etb", nullable = false)
    private BigDecimal loyaltyDiscountEtb;

    @Column(name = "loyalty_balance")
    private Integer loyaltyBalance;

    @Column(name = "loyalty_tier")
    private String loyaltyTier;

    @Column(name = "membership_credit_applied", nullable = false)
    private Boolean membershipCreditApplied;

    @Column(name = "membership_credit_type")
    private String membershipCreditType;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
