package com.barbershop.service;

import com.barbershop.domain.Organization;
import com.barbershop.domain.OrganizationSubscription;
import com.barbershop.domain.SubscriptionPlan;
import com.barbershop.repository.*;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SaasSubscriptionService {

    public static final int TRIAL_DAYS = 14;
    public static final int GRACE_DAYS = 7;
    public static final int BILLING_PERIOD_DAYS = 30;

    private final SubscriptionPlanRepository subscriptionPlanRepository;
    private final OrganizationSubscriptionRepository subscriptionRepository;
    private final BranchRepository branchRepository;
    private final BarberRepository barberRepository;
    private final OrganizationRepository organizationRepository;

    @Transactional(readOnly = true)
    public List<SubscriptionPlan> listPlans() {
        return subscriptionPlanRepository.findAll();
    }

    @Transactional(readOnly = true)
    public SubscriptionSnapshot getSubscription(UUID organizationId) {
        OrganizationSubscription sub = requireSubscription(organizationId);
        UsageReport usage = getUsage(organizationId);
        return toSnapshot(sub, usage);
    }

    @Transactional(readOnly = true)
    public UsageReport getUsage(UUID organizationId) {
        int branches = branchRepository.findByOrganizationIdAndIsActiveTrue(organizationId).size();
        int barbers = countOrgBarbers(organizationId);

        SubscriptionPlan plan = requireSubscription(organizationId).getPlan();
        String recommended = subscriptionPlanRepository.findAll().stream()
                .filter(p -> p.getMaxBranches() >= branches && p.getMaxBarbers() >= barbers)
                .findFirst()
                .map(SubscriptionPlan::getName)
                .orElse("ENTERPRISE");

        return UsageReport.builder()
                .organizationId(organizationId)
                .activeBranches(branches)
                .activeBarbers(barbers)
                .maxBranches(plan.getMaxBranches())
                .maxBarbers(plan.getMaxBarbers())
                .recommendedPlan(recommended)
                .build();
    }

    @Transactional
    public OrganizationSubscription assignTrialPlan(UUID organizationId) {
        if (subscriptionRepository.findByOrganizationId(organizationId).isPresent()) {
            return requireSubscription(organizationId);
        }

        SubscriptionPlan starter = subscriptionPlanRepository.findAll().stream()
                .filter(p -> "STARTER".equalsIgnoreCase(p.getName()))
                .findFirst()
                .orElseThrow(() -> new IllegalStateException("STARTER plan not configured"));

        ZonedDateTime now = ZonedDateTime.now();
        OrganizationSubscription sub = OrganizationSubscription.builder()
                .organization(organizationRepository.getReferenceById(organizationId))
                .plan(starter)
                .status("TRIAL")
                .trialEndsAt(now.plusDays(TRIAL_DAYS))
                .currentPeriodStart(now)
                .currentPeriodEnd(now.plusDays(TRIAL_DAYS))
                .build();

        return subscriptionRepository.save(sub);
    }

    @Transactional
    public OrganizationSubscription changePlan(UUID organizationId, UUID planId) {
        OrganizationSubscription sub = requireSubscription(organizationId);
        SubscriptionPlan plan = subscriptionPlanRepository.findById(planId)
                .orElseThrow(() -> new IllegalArgumentException("Plan not found"));

        UsageReport usage = getUsage(organizationId);
        if (usage.getActiveBranches() > plan.getMaxBranches()) {
            throw new IllegalStateException("Too many active branches for " + plan.getName());
        }
        if (usage.getActiveBarbers() > plan.getMaxBarbers()) {
            throw new IllegalStateException("Too many barbers for " + plan.getName());
        }

        sub.setPlan(plan);
        return subscriptionRepository.save(sub);
    }

    @Transactional
    public void activatePaidPeriod(UUID organizationId, SubscriptionPlan plan, ZonedDateTime periodStart) {
        OrganizationSubscription sub = requireSubscription(organizationId);
        ZonedDateTime periodEnd = periodStart.plusDays(BILLING_PERIOD_DAYS);
        sub.setPlan(plan);
        sub.setStatus("ACTIVE");
        sub.setTrialEndsAt(null);
        sub.setGraceEndsAt(null);
        sub.setCurrentPeriodStart(periodStart);
        sub.setCurrentPeriodEnd(periodEnd);
        subscriptionRepository.save(sub);
    }

    @Transactional
    public void assertOrgCanOperate(UUID organizationId) {
        OrganizationSubscription sub = requireSubscription(organizationId);
        refreshLifecycleStatus(sub);
        if ("SUSPENDED".equals(sub.getStatus()) || "CANCELLED".equals(sub.getStatus())) {
            throw new IllegalStateException("Organization subscription is " + sub.getStatus().toLowerCase()
                    + ". Renew billing to continue.");
        }
    }

    @Transactional
    public void assertCanCreateBranch(UUID organizationId) {
        assertOrgCanOperate(organizationId);
        OrganizationSubscription sub = requireSubscription(organizationId);
        int branches = branchRepository.findByOrganizationIdAndIsActiveTrue(organizationId).size();
        if (branches >= sub.getPlan().getMaxBranches()) {
            throw new IllegalStateException("Branch limit reached for " + sub.getPlan().getName()
                    + " plan (" + sub.getPlan().getMaxBranches() + "). Upgrade to add more.");
        }
    }

    @Transactional
    public void assertCanCreateBarber(UUID organizationId) {
        assertOrgCanOperate(organizationId);
        OrganizationSubscription sub = requireSubscription(organizationId);
        int barbers = countOrgBarbers(organizationId);
        if (barbers >= sub.getPlan().getMaxBarbers()) {
            throw new IllegalStateException("Barber limit reached for " + sub.getPlan().getName()
                    + " plan (" + sub.getPlan().getMaxBarbers() + "). Upgrade to add more.");
        }
    }

    @Transactional(readOnly = true)
    public void assertFeature(UUID organizationId, String feature) {
        assertOrgCanOperate(organizationId);
        SubscriptionPlan plan = requireSubscription(organizationId).getPlan();
        boolean allowed = switch (feature) {
            case "pos" -> Boolean.TRUE.equals(plan.getFeaturePos());
            case "inventory" -> Boolean.TRUE.equals(plan.getFeatureInventory());
            case "ai" -> Boolean.TRUE.equals(plan.getFeatureAi());
            case "analytics" -> Boolean.TRUE.equals(plan.getFeatureAnalytics());
            default -> throw new IllegalArgumentException("Unknown feature: " + feature);
        };
        if (!allowed) {
            throw new IllegalStateException(feature.toUpperCase() + " is not included in your "
                    + plan.getName() + " plan. Upgrade to unlock.");
        }
    }

    @Transactional(readOnly = true)
    public UsageReport getBasicUsage(UUID organizationId) {
        int branches = branchRepository.findByOrganizationIdAndIsActiveTrue(organizationId).size();
        int barbers = countOrgBarbers(organizationId);
        return UsageReport.builder()
                .organizationId(organizationId)
                .activeBranches(branches)
                .activeBarbers(barbers)
                .build();
    }

    @Transactional
    public OrganizationSubscription ensureSubscriptionExists(UUID organizationId) {
        return subscriptionRepository.findByOrganizationId(organizationId)
                .orElseGet(() -> assignTrialPlan(organizationId));
    }

    @Transactional
    public OrganizationSubscription adminUpdateStatus(UUID organizationId, String status) {
        OrganizationSubscription sub = requireSubscription(organizationId);
        sub.setStatus(status);
        if ("ACTIVE".equals(status)) {
            sub.setGraceEndsAt(null);
        }
        if ("SUSPENDED".equals(status) || "CANCELLED".equals(status)) {
            sub.setGraceEndsAt(null);
        }
        return subscriptionRepository.save(sub);
    }

    @Transactional
    public OrganizationSubscription adminAssignPlan(UUID organizationId, UUID planId) {
        OrganizationSubscription sub = requireSubscription(organizationId);
        SubscriptionPlan plan = subscriptionPlanRepository.findById(planId)
                .orElseThrow(() -> new IllegalArgumentException("Plan not found"));
        sub.setPlan(plan);
        return subscriptionRepository.save(sub);
    }

    @Transactional
    public OrganizationSubscription adminExtendTrial(UUID organizationId, int days) {
        OrganizationSubscription sub = requireSubscription(organizationId);
        ZonedDateTime base = sub.getTrialEndsAt() != null ? sub.getTrialEndsAt() : ZonedDateTime.now();
        sub.setTrialEndsAt(base.plusDays(days));
        sub.setCurrentPeriodEnd(sub.getTrialEndsAt());
        if ("SUSPENDED".equals(sub.getStatus()) || "GRACE".equals(sub.getStatus())) {
            sub.setStatus("TRIAL");
            sub.setGraceEndsAt(null);
        }
        return subscriptionRepository.save(sub);
    }

    @Transactional
    public int processExpiredSubscriptions() {
        List<OrganizationSubscription> subs = subscriptionRepository.findByStatusIn(
                List.of("TRIAL", "ACTIVE", "GRACE"));
        int updated = 0;
        for (OrganizationSubscription sub : subs) {
            if (refreshLifecycleStatus(sub)) {
                updated++;
            }
        }
        return updated;
    }

    private boolean refreshLifecycleStatus(OrganizationSubscription sub) {
        ZonedDateTime now = ZonedDateTime.now();
        String before = sub.getStatus();

        if ("TRIAL".equals(sub.getStatus()) && sub.getTrialEndsAt() != null && now.isAfter(sub.getTrialEndsAt())) {
            sub.setStatus("GRACE");
            sub.setGraceEndsAt(now.plusDays(GRACE_DAYS));
            subscriptionRepository.save(sub);
            return !before.equals(sub.getStatus());
        }

        if ("ACTIVE".equals(sub.getStatus()) && sub.getCurrentPeriodEnd() != null && now.isAfter(sub.getCurrentPeriodEnd())) {
            sub.setStatus("GRACE");
            sub.setGraceEndsAt(now.plusDays(GRACE_DAYS));
            subscriptionRepository.save(sub);
            return !before.equals(sub.getStatus());
        }

        if ("GRACE".equals(sub.getStatus()) && sub.getGraceEndsAt() != null && now.isAfter(sub.getGraceEndsAt())) {
            sub.setStatus("SUSPENDED");
            subscriptionRepository.save(sub);
            return !before.equals(sub.getStatus());
        }

        return false;
    }

    private OrganizationSubscription requireSubscription(UUID organizationId) {
        return subscriptionRepository.findByOrganizationId(organizationId)
                .orElseThrow(() -> new IllegalStateException("No subscription configured for organization"));
    }

    private int countOrgBarbers(UUID organizationId) {
        return branchRepository.findByOrganizationId(organizationId).stream()
                .mapToInt(b -> barberRepository.findByBranchId(b.getId()).size())
                .sum();
    }

    private SubscriptionSnapshot toSnapshot(OrganizationSubscription sub, UsageReport usage) {
        SubscriptionPlan plan = sub.getPlan();
        return SubscriptionSnapshot.builder()
                .organizationId(sub.getOrganization().getId())
                .planId(plan.getId())
                .planName(plan.getName())
                .status(sub.getStatus())
                .trialEndsAt(sub.getTrialEndsAt())
                .currentPeriodStart(sub.getCurrentPeriodStart())
                .currentPeriodEnd(sub.getCurrentPeriodEnd())
                .graceEndsAt(sub.getGraceEndsAt())
                .monthlyPriceEtb(plan.getMonthlyPriceEtb())
                .maxBranches(plan.getMaxBranches())
                .maxBarbers(plan.getMaxBarbers())
                .maxCustomers(plan.getMaxCustomers())
                .featurePos(Boolean.TRUE.equals(plan.getFeaturePos()))
                .featureInventory(Boolean.TRUE.equals(plan.getFeatureInventory()))
                .featureAi(Boolean.TRUE.equals(plan.getFeatureAi()))
                .featureAnalytics(Boolean.TRUE.equals(plan.getFeatureAnalytics()))
                .activeBranches(usage.getActiveBranches())
                .activeBarbers(usage.getActiveBarbers())
                .build();
    }

    @Data
    @Builder
    public static class UsageReport {
        private UUID organizationId;
        private int activeBranches;
        private int activeBarbers;
        private int maxBranches;
        private int maxBarbers;
        private String recommendedPlan;
    }

    @Data
    @Builder
    public static class SubscriptionSnapshot {
        private UUID organizationId;
        private UUID planId;
        private String planName;
        private String status;
        private ZonedDateTime trialEndsAt;
        private ZonedDateTime currentPeriodStart;
        private ZonedDateTime currentPeriodEnd;
        private ZonedDateTime graceEndsAt;
        private java.math.BigDecimal monthlyPriceEtb;
        private int maxBranches;
        private int maxBarbers;
        private int maxCustomers;
        private boolean featurePos;
        private boolean featureInventory;
        private boolean featureAi;
        private boolean featureAnalytics;
        private int activeBranches;
        private int activeBarbers;
    }
}
