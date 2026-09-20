package com.barbershop.marketing;

import com.barbershop.crm.CustomerSegmentMatcher;
import com.barbershop.domain.Appointment;
import com.barbershop.domain.Customer;
import com.barbershop.domain.MarketingRule;
import com.barbershop.domain.NotificationLog;
import com.barbershop.notification.NotificationDispatchService;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.MarketingRuleRepository;
import com.barbershop.repository.NotificationLogRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.LoyaltyService;
import com.barbershop.settings.SettingsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

/**
 * Connects CRM segments to marketing campaigns:
 * Segment → Audience → Notification → Delivery → Analytics.
 */
@Service
@RequiredArgsConstructor
public class MarketingCampaignService {

    private static final int ATTRIBUTION_DAYS = 14;

    private final MarketingRuleRepository marketingRuleRepository;
    private final CustomerRepository customerRepository;
    private final AppointmentRepository appointmentRepository;
    private final NotificationLogRepository notificationLogRepository;
    private final NotificationDispatchService notificationDispatchService;
    private final TenantAccessService tenantAccessService;
    private final SettingsService settingsService;
    private final LoyaltyService loyaltyService;

    @Data
    @Builder
    public static class AudienceMember {
        private UUID customerId;
        private String fullName;
        private String phone;
        private String segment;
        private ZonedDateTime lastVisitAt;
        private int totalVisits;
    }

    @Data
    @Builder
    public static class AudiencePreview {
        private UUID ruleId;
        private String ruleName;
        private String targetSegment;
        private String channel;
        private int audienceSize;
        private List<AudienceMember> sample;
    }

    @Data
    @Builder
    public static class DispatchResult {
        private UUID ruleId;
        private int audienceSize;
        private int sent;
        private int failed;
        private int skippedNoPhone;
        private int skippedUpcoming;
    }

    @Data
    @Builder
    public static class CampaignStats {
        private UUID ruleId;
        private String ruleName;
        private String targetSegment;
        private String channel;
        private int audienceSize;
        private int notificationsSent;
        private int notificationsFailed;
        private int bookingsAttributed;
        private int attributionWindowDays;
    }

    @Transactional(readOnly = true)
    public AudiencePreview previewAudience(AuthenticatedUser user, UUID ruleId) {
        MarketingRule rule = requireOrgRule(user, ruleId);
        List<AudienceMember> audience = resolveAudience(rule);
        List<AudienceMember> sample = audience.size() > 25 ? audience.subList(0, 25) : audience;
        return AudiencePreview.builder()
                .ruleId(rule.getId())
                .ruleName(rule.getName())
                .targetSegment(rule.getTargetSegment())
                .channel(rule.getChannel())
                .audienceSize(audience.size())
                .sample(sample)
                .build();
    }

    @Transactional
    public DispatchResult dispatchNow(AuthenticatedUser user, UUID ruleId) {
        MarketingRule rule = requireOrgRule(user, ruleId);
        if (!Boolean.TRUE.equals(rule.getIsActive())) {
            throw new IllegalStateException("Campaign is inactive");
        }
        UUID orgId = rule.getOrganization().getId();
        if (!settingsService.isMarketingEnabled(orgId)) {
            throw new IllegalStateException("Marketing is disabled for this organization");
        }

        List<AudienceMember> audience = resolveAudience(rule);
        int sent = 0;
        int failed = 0;
        int skippedNoPhone = 0;
        int skippedUpcoming = 0;

        for (AudienceMember member : audience) {
            if (member.getPhone() == null || member.getPhone().isBlank()) {
                skippedNoPhone++;
                continue;
            }
            if (hasUpcomingBooking(member.getCustomerId(), orgId)) {
                skippedUpcoming++;
                continue;
            }
            String message = renderTemplate(rule.getMessageTemplate(), member.getFullName());
            String channel = rule.getActionType() != null
                    && com.barbershop.marketing.MarketingCatalog.MESSAGE_CHANNELS.contains(rule.getActionType())
                    ? rule.getActionType()
                    : rule.getChannel();
            NotificationLog log = notificationDispatchService.sendMarketingCampaign(
                    member.getPhone(),
                    message,
                    member.getCustomerId(),
                    channel,
                    rule.getId(),
                    rule.getTriggerType() != null ? rule.getTriggerType() : rule.getRuleType()
            );
            if ("SENT".equals(log.getStatus())) {
                sent++;
            } else {
                failed++;
            }
        }

        return DispatchResult.builder()
                .ruleId(rule.getId())
                .audienceSize(audience.size())
                .sent(sent)
                .failed(failed)
                .skippedNoPhone(skippedNoPhone)
                .skippedUpcoming(skippedUpcoming)
                .build();
    }

    @Transactional(readOnly = true)
    public CampaignStats stats(AuthenticatedUser user, UUID ruleId) {
        MarketingRule rule = requireOrgRule(user, ruleId);
        int audienceSize = resolveAudience(rule).size();

        List<NotificationLog> logs = notificationLogRepository.findByMarketingRuleIdOrderBySentAtDesc(ruleId);
        int sent = (int) logs.stream().filter(l -> "SENT".equals(l.getStatus())).count();
        int failed = (int) logs.stream().filter(l -> "FAILED".equals(l.getStatus())).count();
        int bookings = countAttributedBookings(rule.getOrganization().getId(), logs);

        return CampaignStats.builder()
                .ruleId(rule.getId())
                .ruleName(rule.getName())
                .targetSegment(rule.getTargetSegment())
                .channel(rule.getChannel())
                .audienceSize(audienceSize)
                .notificationsSent(sent)
                .notificationsFailed(failed)
                .bookingsAttributed(bookings)
                .attributionWindowDays(ATTRIBUTION_DAYS)
                .build();
    }

    /** Used by the weekly scheduler. */
    @Transactional
    public int dispatchRule(MarketingRule rule) {
        UUID orgId = rule.getOrganization().getId();
        if (!settingsService.isMarketingEnabled(orgId)) {
            return 0;
        }
        int sent = 0;
        for (AudienceMember member : resolveAudience(rule)) {
            if (member.getPhone() == null || member.getPhone().isBlank()) {
                continue;
            }
            if (hasUpcomingBooking(member.getCustomerId(), orgId)) {
                continue;
            }
            String message = renderTemplate(rule.getMessageTemplate(), member.getFullName());
            String channel = rule.getActionType() != null
                    && com.barbershop.marketing.MarketingCatalog.MESSAGE_CHANNELS.contains(rule.getActionType())
                    ? rule.getActionType()
                    : rule.getChannel();
            NotificationLog log = notificationDispatchService.sendMarketingCampaign(
                    member.getPhone(),
                    message,
                    member.getCustomerId(),
                    channel,
                    rule.getId(),
                    rule.getTriggerType() != null ? rule.getTriggerType() : rule.getRuleType()
            );
            if ("SENT".equals(log.getStatus())) {
                sent++;
            }
        }
        return sent;
    }

    private List<AudienceMember> resolveAudience(MarketingRule rule) {
        UUID orgId = rule.getOrganization().getId();
        int inactiveDays = rule.getDaysThreshold() != null
                ? rule.getDaysThreshold()
                : CustomerSegmentMatcher.DEFAULT_INACTIVE_DAYS;

        // Prefer trigger_type; fall back to legacy rule_type for audience resolution
        String segment = rule.getTargetSegment();
        if (segment == null || segment.isBlank()) {
            segment = "INACTIVE";
        }
        // CUSTOMER_INACTIVE campaigns use daysThreshold; others use CRM default for segment label
        String trigger = rule.getTriggerType() != null
                ? rule.getTriggerType()
                : com.barbershop.marketing.MarketingCatalog.triggerFromLegacy(rule.getRuleType());
        int matchInactiveDays = "CUSTOMER_INACTIVE".equals(trigger) || "INACTIVE".equalsIgnoreCase(segment)
                ? inactiveDays
                : CustomerSegmentMatcher.DEFAULT_INACTIVE_DAYS;

        List<UUID> customerIds = appointmentRepository.findDistinctCustomerIdsByOrganizationId(orgId);
        List<AudienceMember> audience = new ArrayList<>();
        Set<UUID> seen = new HashSet<>();

        for (UUID customerId : customerIds) {
            if (!seen.add(customerId)) continue;
            Customer customer = customerRepository.findById(customerId).orElse(null);
            if (customer == null) continue;
            if (customer.getTotalVisits() == null || customer.getTotalVisits() <= 0) continue;

            String loyaltyTier = loyaltyTier(customerId);
            if (!CustomerSegmentMatcher.matchesTarget(
                    segment, customer, loyaltyTier, matchInactiveDays)) {
                continue;
            }

            // Branch condition
            if (rule.getBranchId() != null) {
                // Audience for inactive is org-wide; branch filter applied when event has branch.
                // For scheduled inactive, skip branch-specific unless customer last visited that branch — keep simple: require no branch filter or ALL
            }

            if (rule.getMinVisitCount() != null && customer.getTotalVisits() < rule.getMinVisitCount()) {
                continue;
            }

            String segmentLabel = CustomerSegmentMatcher.resolve(
                    customer, loyaltyTier, CustomerSegmentMatcher.DEFAULT_INACTIVE_DAYS);

            audience.add(AudienceMember.builder()
                    .customerId(customerId)
                    .fullName(customer.getFullName())
                    .phone(customer.getPhone())
                    .segment(segmentLabel)
                    .lastVisitAt(customer.getLastVisitAt())
                    .totalVisits(customer.getTotalVisits())
                    .build());
        }
        return audience;
    }

    private int countAttributedBookings(UUID orgId, List<NotificationLog> logs) {
        Set<UUID> countedAppointments = new HashSet<>();
        for (NotificationLog log : logs) {
            if (!"SENT".equals(log.getStatus()) || log.getCustomer() == null || log.getSentAt() == null) {
                continue;
            }
            UUID customerId = log.getCustomer().getId();
            ZonedDateTime windowEnd = log.getSentAt().plusDays(ATTRIBUTION_DAYS);
            List<Appointment> booked = appointmentRepository
                    .findByCustomerIdAndBranchOrganizationIdAndStatus(customerId, orgId, "BOOKED");
            List<Appointment> completed = appointmentRepository
                    .findByCustomerIdAndBranchOrganizationIdAndStatus(customerId, orgId, "COMPLETED");
            List<Appointment> pending = appointmentRepository
                    .findByCustomerIdAndBranchOrganizationIdAndStatus(customerId, orgId, "PENDING_PAYMENT");

            for (Appointment a : concat(booked, completed, pending)) {
                ZonedDateTime created = a.getCreatedAt() != null ? a.getCreatedAt() : a.getStartTime();
                if (created == null) continue;
                if (!created.isBefore(log.getSentAt()) && created.isBefore(windowEnd)) {
                    countedAppointments.add(a.getId());
                }
            }
        }
        return countedAppointments.size();
    }

    @SafeVarargs
    private static List<Appointment> concat(List<Appointment>... lists) {
        List<Appointment> all = new ArrayList<>();
        for (List<Appointment> list : lists) {
            if (list != null) all.addAll(list);
        }
        return all;
    }

    private boolean hasUpcomingBooking(UUID customerId, UUID orgId) {
        return !appointmentRepository
                .findByCustomerIdAndBranchOrganizationIdAndStatus(customerId, orgId, "BOOKED").isEmpty()
                || !appointmentRepository
                .findByCustomerIdAndBranchOrganizationIdAndStatus(customerId, orgId, "PENDING_PAYMENT").isEmpty();
    }

    private String loyaltyTier(UUID customerId) {
        List<LoyaltyService.LoyaltySummary> accounts = loyaltyService.getCustomerLoyalty(customerId);
        if (accounts.isEmpty()) return "STANDARD";
        return accounts.get(0).getVipTier();
    }

    private MarketingRule requireOrgRule(AuthenticatedUser user, UUID ruleId) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        MarketingRule rule = marketingRuleRepository.findById(ruleId)
                .orElseThrow(() -> new IllegalArgumentException("Marketing rule not found"));
        if (!rule.getOrganization().getId().equals(orgId)) {
            throw new org.springframework.security.access.AccessDeniedException("Rule belongs to another organization");
        }
        return rule;
    }

    static String renderTemplate(String template, String name) {
        String body = template == null || template.isBlank()
                ? "Hi {name}! It's been a while — book your next cut before slots fill up."
                : template;
        return body.replace("{name}", name != null ? name : "there");
    }
}
