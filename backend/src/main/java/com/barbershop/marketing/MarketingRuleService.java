package com.barbershop.marketing;

import com.barbershop.domain.MarketingRule;
import com.barbershop.domain.Organization;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.MarketingRuleRepository;
import com.barbershop.repository.OrganizationRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class MarketingRuleService {

    private final MarketingRuleRepository marketingRuleRepository;
    private final OrganizationRepository organizationRepository;
    private final TenantAccessService tenantAccessService;

    @Data
    @Builder
    public static class MarketingRuleDto {
        private UUID id;
        private String name;
        private String trigger;
        private String action;
        private String ruleType;
        private String targetSegment;
        private String channel;
        private String messageTemplate;
        private int daysThreshold;
        private UUID branchId;
        private UUID serviceId;
        private BigDecimal minSpendEtb;
        private Integer minVisitCount;
        private Integer loyaltyMilestoneVisits;
        private Integer loyaltyPointsReward;
        private boolean active;
    }

    @Data
    public static class UpsertRequest {
        private String name;
        /** Preferred: CUSTOMER_INACTIVE, BIRTHDAY, … */
        private String trigger;
        /** Preferred: SMS, WHATSAPP, … LOYALTY_REWARD */
        private String action;
        /** Legacy alias for trigger. */
        private String ruleType;
        private String targetSegment;
        /** Legacy alias for action when messaging. */
        private String channel;
        private String messageTemplate;
        private Integer daysThreshold;
        private UUID branchId;
        private UUID serviceId;
        private BigDecimal minSpendEtb;
        private Integer minVisitCount;
        private Integer loyaltyMilestoneVisits;
        private Integer loyaltyPointsReward;
        private Boolean active;
    }

    @Data
    @Builder
    public static class CatalogDto {
        private List<String> triggers;
        private List<String> actions;
        private List<String> segments;
    }

    @Transactional(readOnly = true)
    public CatalogDto catalog() {
        return CatalogDto.builder()
                .triggers(MarketingCatalog.triggerList())
                .actions(MarketingCatalog.actionList())
                .segments(List.copyOf(MarketingCatalog.SEGMENTS))
                .build();
    }

    @Transactional(readOnly = true)
    public List<MarketingRuleDto> listRules(AuthenticatedUser user) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        return marketingRuleRepository.findByOrganizationIdOrderByNameAsc(orgId).stream()
                .map(this::toDto)
                .toList();
    }

    @Transactional
    public MarketingRuleDto create(AuthenticatedUser user, UpsertRequest request) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        Organization org = organizationRepository.findById(orgId)
                .orElseThrow(() -> new IllegalArgumentException("Organization not found"));

        String trigger = resolveTrigger(request);
        String action = resolveAction(request);

        MarketingRule rule = MarketingRule.builder()
                .organization(org)
                .name(requireText(request.getName(), "name"))
                .triggerType(trigger)
                .actionType(action)
                .ruleType(MarketingCatalog.legacyRuleType(trigger))
                .targetSegment(normalizeSegment(request.getTargetSegment()))
                .channel(messagingChannel(action))
                .messageTemplate(request.getMessageTemplate() != null && !request.getMessageTemplate().isBlank()
                        ? request.getMessageTemplate().trim()
                        : defaultTemplate(trigger, action))
                .daysThreshold(clampDays(request.getDaysThreshold()))
                .branchId(request.getBranchId())
                .serviceId(request.getServiceId())
                .minSpendEtb(request.getMinSpendEtb())
                .minVisitCount(request.getMinVisitCount())
                .loyaltyMilestoneVisits(request.getLoyaltyMilestoneVisits())
                .loyaltyPointsReward(request.getLoyaltyPointsReward())
                .isActive(request.getActive() == null || request.getActive())
                .build();

        return toDto(marketingRuleRepository.save(rule));
    }

    @Transactional
    public MarketingRuleDto update(AuthenticatedUser user, UUID ruleId, UpsertRequest request) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        MarketingRule rule = marketingRuleRepository.findById(ruleId)
                .orElseThrow(() -> new IllegalArgumentException("Marketing rule not found"));
        if (!rule.getOrganization().getId().equals(orgId)) {
            throw new org.springframework.security.access.AccessDeniedException("Rule belongs to another organization");
        }

        if (request.getName() != null) rule.setName(requireText(request.getName(), "name"));
        if (request.getTrigger() != null || request.getRuleType() != null) {
            String trigger = resolveTrigger(request);
            rule.setTriggerType(trigger);
            rule.setRuleType(MarketingCatalog.legacyRuleType(trigger));
        }
        if (request.getAction() != null || request.getChannel() != null) {
            String action = resolveAction(request);
            rule.setActionType(action);
            rule.setChannel(messagingChannel(action));
        }
        if (request.getTargetSegment() != null) rule.setTargetSegment(normalizeSegment(request.getTargetSegment()));
        if (request.getMessageTemplate() != null) {
            rule.setMessageTemplate(requireText(request.getMessageTemplate(), "messageTemplate"));
        }
        if (request.getDaysThreshold() != null) rule.setDaysThreshold(clampDays(request.getDaysThreshold()));
        rule.setBranchId(request.getBranchId());
        rule.setServiceId(request.getServiceId());
        if (request.getMinSpendEtb() != null) rule.setMinSpendEtb(request.getMinSpendEtb());
        if (request.getMinVisitCount() != null) rule.setMinVisitCount(request.getMinVisitCount());
        if (request.getLoyaltyMilestoneVisits() != null) {
            rule.setLoyaltyMilestoneVisits(request.getLoyaltyMilestoneVisits());
        }
        if (request.getLoyaltyPointsReward() != null) {
            rule.setLoyaltyPointsReward(request.getLoyaltyPointsReward());
        }
        if (request.getActive() != null) rule.setIsActive(request.getActive());

        return toDto(marketingRuleRepository.save(rule));
    }

    @Transactional
    public void delete(AuthenticatedUser user, UUID ruleId) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        MarketingRule rule = marketingRuleRepository.findById(ruleId)
                .orElseThrow(() -> new IllegalArgumentException("Marketing rule not found"));
        if (!rule.getOrganization().getId().equals(orgId)) {
            throw new org.springframework.security.access.AccessDeniedException("Rule belongs to another organization");
        }
        marketingRuleRepository.delete(rule);
    }

    private MarketingRuleDto toDto(MarketingRule rule) {
        String trigger = rule.getTriggerType() != null
                ? rule.getTriggerType()
                : MarketingCatalog.triggerFromLegacy(rule.getRuleType());
        String action = rule.getActionType() != null ? rule.getActionType() : rule.getChannel();
        return MarketingRuleDto.builder()
                .id(rule.getId())
                .name(rule.getName())
                .trigger(trigger)
                .action(action)
                .ruleType(rule.getRuleType())
                .targetSegment(rule.getTargetSegment())
                .channel(rule.getChannel())
                .messageTemplate(rule.getMessageTemplate())
                .daysThreshold(rule.getDaysThreshold() != null ? rule.getDaysThreshold() : 21)
                .branchId(rule.getBranchId())
                .serviceId(rule.getServiceId())
                .minSpendEtb(rule.getMinSpendEtb())
                .minVisitCount(rule.getMinVisitCount())
                .loyaltyMilestoneVisits(rule.getLoyaltyMilestoneVisits())
                .loyaltyPointsReward(rule.getLoyaltyPointsReward())
                .active(Boolean.TRUE.equals(rule.getIsActive()))
                .build();
    }

    private String resolveTrigger(UpsertRequest request) {
        String raw = request.getTrigger() != null && !request.getTrigger().isBlank()
                ? request.getTrigger()
                : request.getRuleType();
        String value = MarketingCatalog.triggerFromLegacy(raw);
        if (!MarketingCatalog.TRIGGERS.contains(value)) {
            throw new IllegalArgumentException("Unsupported trigger: " + value);
        }
        return value;
    }

    private String resolveAction(UpsertRequest request) {
        String raw = request.getAction() != null && !request.getAction().isBlank()
                ? request.getAction().trim().toUpperCase()
                : (request.getChannel() != null ? request.getChannel().trim().toUpperCase() : "SMS");
        if (!MarketingCatalog.ACTIONS.contains(raw)) {
            throw new IllegalArgumentException("Unsupported action: " + raw);
        }
        return raw;
    }

    private String messagingChannel(String action) {
        if (MarketingCatalog.MESSAGE_CHANNELS.contains(action)) {
            return action;
        }
        return "SMS";
    }

    private String defaultTemplate(String trigger, String action) {
        if ("LOYALTY_REWARD".equals(action)) {
            return "Hi {name}! You earned {points} loyalty points.";
        }
        return switch (trigger) {
            case "BIRTHDAY" -> "Happy birthday {name}! Treat yourself to a fresh cut on us.";
            case "NEW_CUSTOMER" -> "Welcome {name}! Thanks for joining us — book your next visit anytime.";
            case "ABANDONED_BOOKING" -> "Hi {name}, your booking hold expired. Ready to rebook?";
            case "MEMBERSHIP_EXPIRING" -> "Hi {name}, your membership is expiring soon — renew to keep your perks.";
            case "APPOINTMENT_COMPLETED" -> "Thanks {name}! Hope you love the cut — see you next time.";
            case "LOYALTY_MILESTONE" -> "Congrats {name}! You hit a loyalty milestone.";
            default -> "Hi {name}! It's been a while — book your next cut before slots fill up.";
        };
    }

    private String requireText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException(field + " is required");
        }
        return value.trim();
    }

    private String normalizeSegment(String segment) {
        String value = segment == null || segment.isBlank() ? "ALL" : segment.trim().toUpperCase();
        if (!MarketingCatalog.SEGMENTS.contains(value)) {
            throw new IllegalArgumentException("Unsupported target segment: " + value);
        }
        return value;
    }

    private int clampDays(Integer days) {
        int value = days == null ? 21 : days;
        if (value < 1 || value > 365) {
            throw new IllegalArgumentException("daysThreshold must be between 1 and 365");
        }
        return value;
    }
}
