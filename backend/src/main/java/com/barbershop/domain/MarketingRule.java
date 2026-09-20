package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "marketing_rules")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MarketingRule {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "organization_id", nullable = false)
    private Organization organization;

    @Column(nullable = false)
    private String name;

    /**
     * Legacy alias of {@link #triggerType}. Kept for older clients/schedulers.
     * Prefer triggerType going forward.
     */
    @Column(name = "rule_type", nullable = false)
    private String ruleType;

    /** CUSTOMER_INACTIVE, BIRTHDAY, APPOINTMENT_COMPLETED, MEMBERSHIP_EXPIRING,
     *  LOYALTY_MILESTONE, NEW_CUSTOMER, ABANDONED_BOOKING */
    @Column(name = "trigger_type", nullable = false)
    private String triggerType;

    /** PUSH, SMS, WHATSAPP, EMAIL, LOYALTY_REWARD */
    @Column(name = "action_type", nullable = false)
    private String actionType;

    /** Legacy channel mirror of action when action is a messaging channel. */
    @Column(nullable = false)
    private String channel;

    @Column(name = "target_segment", nullable = false)
    private String targetSegment;

    @Column(name = "message_template", nullable = false, columnDefinition = "TEXT")
    private String messageTemplate;

    /** Inactive days / membership expiring-within days. */
    @Column(name = "days_threshold", nullable = false)
    private Integer daysThreshold;

    @Column(name = "branch_id")
    private UUID branchId;

    @Column(name = "service_id")
    private UUID serviceId;

    @Column(name = "min_spend_etb")
    private BigDecimal minSpendEtb;

    @Column(name = "min_visit_count")
    private Integer minVisitCount;

    @Column(name = "loyalty_milestone_visits")
    private Integer loyaltyMilestoneVisits;

    @Column(name = "loyalty_points_reward")
    private Integer loyaltyPointsReward;

    @Column(name = "is_active", nullable = false)
    private Boolean isActive;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;

    @Column(name = "updated_at", insertable = false, updatable = false)
    private ZonedDateTime updatedAt;
}
