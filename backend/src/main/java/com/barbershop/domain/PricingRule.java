package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "pricing_rules")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PricingRule {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "organization_id", nullable = false)
    private Organization organization;

    @Column(nullable = false)
    private String name;

    @Column(name = "rule_type", nullable = false)
    private String ruleType;

    @Column(name = "amount_etb", nullable = false)
    private BigDecimal amountEtb;

    @Column(name = "amount_type", nullable = false)
    private String amountType;

    @Column(name = "min_barber_rating")
    private BigDecimal minBarberRating;

    @Column(name = "applies_weekend", nullable = false)
    private Boolean appliesWeekend;

    @Column(name = "hour_start")
    private Integer hourStart;

    @Column(name = "hour_end")
    private Integer hourEnd;

    @Column(name = "starts_at")
    private ZonedDateTime startsAt;

    @Column(name = "ends_at")
    private ZonedDateTime endsAt;

    @Column(name = "is_active", nullable = false)
    private Boolean isActive;

    @Column(nullable = false)
    private Integer priority;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private ZonedDateTime updatedAt;
}
