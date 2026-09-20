package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "memberships")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Membership {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false)
    private String name; // e.g. Fresh Cut, VIP Platinum

    @Column(name = "monthly_price_etb", nullable = false)
    private BigDecimal monthlyPriceEtb;

    @Column(name = "haircuts_allowed", nullable = false)
    private Integer haircutsAllowed;

    @Column(name = "beard_trims_allowed", nullable = false)
    private Integer beardTrimsAllowed;

    @Column(name = "product_discount_pct")
    private BigDecimal productDiscountPct;

    @Column(name = "is_active")
    private Boolean isActive;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
