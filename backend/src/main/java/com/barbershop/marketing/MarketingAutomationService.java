package com.barbershop.marketing;

import com.barbershop.crm.CustomerSegmentMatcher;
import com.barbershop.domain.Customer;
import com.barbershop.domain.CustomerMembership;
import com.barbershop.domain.MarketingRule;
import com.barbershop.domain.NotificationLog;
import com.barbershop.notification.NotificationDispatchService;
import com.barbershop.repository.CustomerMembershipRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.MarketingRuleRepository;
import com.barbershop.service.LoyaltyService;
import com.barbershop.settings.SettingsService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

/**
 * Bounded marketing automation: Trigger → Conditions → Action.
 * Not a full campaign platform.
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class MarketingAutomationService {

    private final MarketingRuleRepository marketingRuleRepository;
    private final CustomerRepository customerRepository;
    private final CustomerMembershipRepository customerMembershipRepository;
    private final NotificationDispatchService notificationDispatchService;
    private final LoyaltyService loyaltyService;
    private final SettingsService settingsService;

    @Transactional
    public int fire(MarketingEvent event) {
        if (event == null || event.organizationId() == null || event.customerId() == null) {
            return 0;
        }
        if (!settingsService.isMarketingEnabled(event.organizationId())) {
            return 0;
        }

        Customer customer = customerRepository.findById(event.customerId()).orElse(null);
        if (customer == null) {
            return 0;
        }

        List<MarketingRule> rules = marketingRuleRepository
                .findByOrganizationIdAndIsActiveTrueAndTriggerType(
                        event.organizationId(), event.trigger());

        int fired = 0;
        for (MarketingRule rule : rules) {
            if (!matchesConditions(rule, event, customer)) {
                continue;
            }
            if (execute(rule, event, customer)) {
                fired++;
            }
        }
        return fired;
    }

    private boolean matchesConditions(MarketingRule rule, MarketingEvent event, Customer customer) {
        if (rule.getBranchId() != null
                && (event.branchId() == null || !rule.getBranchId().equals(event.branchId()))) {
            return false;
        }
        if (rule.getServiceId() != null
                && (event.serviceId() == null || !rule.getServiceId().equals(event.serviceId()))) {
            return false;
        }

        int visits = event.visitCount() != null
                ? event.visitCount()
                : (customer.getTotalVisits() != null ? customer.getTotalVisits() : 0);
        if (rule.getMinVisitCount() != null && visits < rule.getMinVisitCount()) {
            return false;
        }

        BigDecimal spend = event.spendEtb() != null ? event.spendEtb() : BigDecimal.ZERO;
        if (rule.getMinSpendEtb() != null && spend.compareTo(rule.getMinSpendEtb()) < 0) {
            return false;
        }

        String segment = rule.getTargetSegment();
        if (segment != null && !"ALL".equalsIgnoreCase(segment)) {
            String loyaltyTier = loyaltyTier(customer.getId());
            int inactiveDays = rule.getDaysThreshold() != null
                    ? rule.getDaysThreshold()
                    : CustomerSegmentMatcher.DEFAULT_INACTIVE_DAYS;
            if (!CustomerSegmentMatcher.matchesTarget(
                    segment, customer, loyaltyTier, inactiveDays)) {
                return false;
            }
        }

        if ("LOYALTY_MILESTONE".equalsIgnoreCase(rule.getTriggerType())) {
            Integer milestone = rule.getLoyaltyMilestoneVisits();
            if (milestone == null || milestone <= 0) {
                return false;
            }
            // Fire when visit count reaches the milestone exactly (or first time at/above after completion).
            return visits >= milestone && visits - 1 < milestone;
        }

        return true;
    }

    private boolean execute(MarketingRule rule, MarketingEvent event, Customer customer) {
        String action = rule.getActionType() != null ? rule.getActionType().toUpperCase() : "SMS";

        if ("LOYALTY_REWARD".equals(action)) {
            int points = rule.getLoyaltyPointsReward() != null ? rule.getLoyaltyPointsReward() : 0;
            if (points <= 0) {
                log.warn("LOYALTY_REWARD rule {} has no points configured", rule.getId());
                return false;
            }
            UUID barberId = event.barberId();
            if (barberId == null && customer.getFavoriteBarber() != null) {
                barberId = customer.getFavoriteBarber().getId();
            }
            if (barberId == null) {
                log.warn("LOYALTY_REWARD rule {} skipped — no barber for customer {}", rule.getId(), customer.getId());
                return false;
            }
            loyaltyService.grantBonusPoints(customer.getId(), barberId, points, "MARKETING:" + rule.getId());
            // Also send a short confirmation when a template exists.
            if (customer.getPhone() != null && !customer.getPhone().isBlank()
                    && rule.getMessageTemplate() != null && !rule.getMessageTemplate().isBlank()) {
                String msg = render(rule.getMessageTemplate(), customer.getFullName(), points);
                notificationDispatchService.sendMarketingCampaign(
                        customer.getPhone(), msg, customer.getId(), "SMS", rule.getId(), rule.getTriggerType());
            }
            return true;
        }

        if (!MarketingCatalog.MESSAGE_CHANNELS.contains(action)) {
            return false;
        }
        if (customer.getPhone() == null || customer.getPhone().isBlank()) {
            return false;
        }
        if ("EMAIL".equals(action)) {
            // No customer email field yet — fall back to SMS delivery log with EMAIL channel label.
            // Providers can specialize later.
        }

        String msg = render(rule.getMessageTemplate(), customer.getFullName(),
                rule.getLoyaltyPointsReward() != null ? rule.getLoyaltyPointsReward() : 0);
        NotificationLog logEntry = notificationDispatchService.sendMarketingCampaign(
                customer.getPhone(),
                msg,
                customer.getId(),
                action,
                rule.getId(),
                rule.getTriggerType()
        );
        return "SENT".equals(logEntry.getStatus());
    }

    @Transactional(readOnly = true)
    public List<MarketingRule> activeByTrigger(UUID orgId, String trigger) {
        return marketingRuleRepository.findByOrganizationIdAndIsActiveTrueAndTriggerType(orgId, trigger);
    }

    public static boolean isBirthdayToday(Customer customer) {
        if (customer.getDateOfBirth() == null) {
            return false;
        }
        LocalDate today = LocalDate.now();
        LocalDate dob = customer.getDateOfBirth();
        return dob.getMonth() == today.getMonth() && dob.getDayOfMonth() == today.getDayOfMonth();
    }

    public static boolean membershipExpiringWithin(CustomerMembership membership, int days) {
        if (membership == null || !"ACTIVE".equals(membership.getStatus()) || membership.getExpiresAt() == null) {
            return false;
        }
        ZonedDateTime now = ZonedDateTime.now();
        ZonedDateTime until = now.plusDays(Math.max(1, days));
        return membership.getExpiresAt().isAfter(now) && !membership.getExpiresAt().isAfter(until);
    }

    private String loyaltyTier(UUID customerId) {
        var accounts = loyaltyService.getCustomerLoyalty(customerId);
        if (accounts.isEmpty()) return "STANDARD";
        return accounts.get(0).getVipTier();
    }

    static String render(String template, String name, int points) {
        String body = template == null || template.isBlank()
                ? "Hi {name}!"
                : template;
        return body
                .replace("{name}", name != null ? name : "there")
                .replace("{points}", String.valueOf(points));
    }
}
