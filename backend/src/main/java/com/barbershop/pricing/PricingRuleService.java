package com.barbershop.pricing;

import com.barbershop.domain.Organization;
import com.barbershop.domain.PricingRule;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.OrganizationRepository;
import com.barbershop.repository.PricingRuleRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PricingRuleService {

    private final PricingRuleRepository pricingRuleRepository;
    private final OrganizationRepository organizationRepository;
    private final TenantAccessService tenantAccessService;

    @Data
    @Builder
    public static class PricingRuleDto {
        private UUID id;
        private String name;
        private String ruleType;
        private BigDecimal amountEtb;
        private String amountType;
        private BigDecimal minBarberRating;
        private boolean appliesWeekend;
        private Integer hourStart;
        private Integer hourEnd;
        private ZonedDateTime startsAt;
        private ZonedDateTime endsAt;
        private boolean active;
        private int priority;
    }

    @Data
    public static class UpsertRequest {
        private String name;
        private String ruleType;
        private BigDecimal amountEtb;
        private String amountType;
        private BigDecimal minBarberRating;
        private Boolean appliesWeekend;
        private Integer hourStart;
        private Integer hourEnd;
        private ZonedDateTime startsAt;
        private ZonedDateTime endsAt;
        private Boolean active;
        private Integer priority;
    }

    @Transactional(readOnly = true)
    public List<PricingRuleDto> listRules(AuthenticatedUser user) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        return pricingRuleRepository.findByOrganizationIdOrderByPriorityDescNameAsc(orgId).stream()
                .map(this::toDto)
                .toList();
    }

    @Transactional
    public PricingRuleDto create(AuthenticatedUser user, UpsertRequest request) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        Organization org = organizationRepository.findById(orgId)
                .orElseThrow(() -> new IllegalArgumentException("Organization not found"));

        PricingRule rule = PricingRule.builder()
                .organization(org)
                .name(requireText(request.getName(), "name"))
                .ruleType(normalizeType(request.getRuleType()))
                .amountEtb(request.getAmountEtb() != null ? request.getAmountEtb() : BigDecimal.ZERO)
                .amountType(normalizeAmountType(request.getAmountType()))
                .minBarberRating(request.getMinBarberRating())
                .appliesWeekend(Boolean.TRUE.equals(request.getAppliesWeekend()))
                .hourStart(request.getHourStart())
                .hourEnd(request.getHourEnd())
                .startsAt(request.getStartsAt())
                .endsAt(request.getEndsAt())
                .isActive(request.getActive() == null || request.getActive())
                .priority(request.getPriority() != null ? request.getPriority() : 0)
                .build();

        return toDto(pricingRuleRepository.save(rule));
    }

    @Transactional
    public PricingRuleDto update(AuthenticatedUser user, UUID ruleId, UpsertRequest request) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        PricingRule rule = requireOwned(ruleId, orgId);

        if (request.getName() != null) rule.setName(requireText(request.getName(), "name"));
        if (request.getRuleType() != null) rule.setRuleType(normalizeType(request.getRuleType()));
        if (request.getAmountEtb() != null) rule.setAmountEtb(request.getAmountEtb());
        if (request.getAmountType() != null) rule.setAmountType(normalizeAmountType(request.getAmountType()));
        if (request.getMinBarberRating() != null) rule.setMinBarberRating(request.getMinBarberRating());
        if (request.getAppliesWeekend() != null) rule.setAppliesWeekend(request.getAppliesWeekend());
        if (request.getHourStart() != null) rule.setHourStart(request.getHourStart());
        if (request.getHourEnd() != null) rule.setHourEnd(request.getHourEnd());
        if (request.getStartsAt() != null) rule.setStartsAt(request.getStartsAt());
        if (request.getEndsAt() != null) rule.setEndsAt(request.getEndsAt());
        if (request.getActive() != null) rule.setIsActive(request.getActive());
        if (request.getPriority() != null) rule.setPriority(request.getPriority());

        return toDto(pricingRuleRepository.save(rule));
    }

    @Transactional
    public void delete(AuthenticatedUser user, UUID ruleId) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        pricingRuleRepository.delete(requireOwned(ruleId, orgId));
    }

    private PricingRule requireOwned(UUID ruleId, UUID orgId) {
        PricingRule rule = pricingRuleRepository.findById(ruleId)
                .orElseThrow(() -> new IllegalArgumentException("Pricing rule not found"));
        if (!rule.getOrganization().getId().equals(orgId)) {
            throw new org.springframework.security.access.AccessDeniedException("Rule belongs to another organization");
        }
        return rule;
    }

    private PricingRuleDto toDto(PricingRule rule) {
        return PricingRuleDto.builder()
                .id(rule.getId())
                .name(rule.getName())
                .ruleType(rule.getRuleType())
                .amountEtb(rule.getAmountEtb())
                .amountType(rule.getAmountType())
                .minBarberRating(rule.getMinBarberRating())
                .appliesWeekend(Boolean.TRUE.equals(rule.getAppliesWeekend()))
                .hourStart(rule.getHourStart())
                .hourEnd(rule.getHourEnd())
                .startsAt(rule.getStartsAt())
                .endsAt(rule.getEndsAt())
                .active(Boolean.TRUE.equals(rule.getIsActive()))
                .priority(rule.getPriority() != null ? rule.getPriority() : 0)
                .build();
    }

    private String requireText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new IllegalArgumentException(field + " is required");
        }
        return value.trim();
    }

    private String normalizeType(String type) {
        String value = type == null ? "" : type.trim().toUpperCase();
        if (!List.of("WEEKEND_PEAK", "VIP_BARBER", "OFF_PEAK", "PEAK_HOUR", "PROMO").contains(value)) {
            throw new IllegalArgumentException("Unsupported pricing rule type: " + type);
        }
        return value;
    }

    private String normalizeAmountType(String type) {
        String value = type == null || type.isBlank() ? "FIXED" : type.trim().toUpperCase();
        if (!List.of("FIXED", "PERCENT").contains(value)) {
            throw new IllegalArgumentException("amountType must be FIXED or PERCENT");
        }
        return value;
    }
}
