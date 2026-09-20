package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;
import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "subscription_plans")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class SubscriptionPlan {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(nullable = false, unique = true)
    private String name;

    @Column(name = "max_branches", nullable = false)
    private Integer maxBranches;

    @Column(name = "max_barbers", nullable = false)
    private Integer maxBarbers;

    @Column(name = "monthly_price_etb", nullable = false)
    private BigDecimal monthlyPriceEtb;

    @Column(name = "max_customers", nullable = false)
    private Integer maxCustomers;

    @Column(name = "feature_pos", nullable = false)
    private Boolean featurePos;

    @Column(name = "feature_inventory", nullable = false)
    private Boolean featureInventory;

    @Column(name = "feature_ai", nullable = false)
    private Boolean featureAi;

    @Column(name = "feature_analytics", nullable = false)
    private Boolean featureAnalytics;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
