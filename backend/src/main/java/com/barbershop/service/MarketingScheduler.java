package com.barbershop.service;

import com.barbershop.crm.CustomerSegmentMatcher;
import com.barbershop.domain.Customer;
import com.barbershop.domain.CustomerMembership;
import com.barbershop.domain.MarketingRule;
import com.barbershop.domain.Organization;
import com.barbershop.marketing.MarketingAutomationService;
import com.barbershop.marketing.MarketingCampaignService;
import com.barbershop.marketing.MarketingEvent;
import com.barbershop.repository.CustomerMembershipRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.MarketingRuleRepository;
import com.barbershop.repository.OrganizationRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Component
@RequiredArgsConstructor
@Slf4j
public class MarketingScheduler {

    private final MarketingRuleRepository marketingRuleRepository;
    private final MarketingCampaignService marketingCampaignService;
    private final MarketingAutomationService marketingAutomationService;
    private final CustomerRepository customerRepository;
    private final CustomerMembershipRepository customerMembershipRepository;
    private final OrganizationRepository organizationRepository;
    private final com.barbershop.repository.AppointmentRepository appointmentRepository;

    /** Daily: inactive, birthday, membership expiring. */
    @Scheduled(cron = "0 0 10 * * *")
    public void runDailyTriggers() {
        int inactive = runInactiveCampaigns();
        int birthdays = runBirthdayTriggers();
        int memberships = runMembershipExpiringTriggers();
        log.info("Marketing daily: inactiveSends={} birthdays={} memberships={}",
                inactive, birthdays, memberships);
    }

    private int runInactiveCampaigns() {
        List<MarketingRule> rules = marketingRuleRepository.findByIsActiveTrueAndTriggerType("CUSTOMER_INACTIVE");
        // Also pick up legacy REBOOKING_REMINDER rows not yet backfilled in memory caches
        List<MarketingRule> legacy = marketingRuleRepository.findByIsActiveTrueAndRuleType("REBOOKING_REMINDER");
        Set<UUID> seen = new HashSet<>();
        int sent = 0;
        for (MarketingRule rule : rules) {
            if (seen.add(rule.getId())) {
                sent += marketingCampaignService.dispatchRule(rule);
            }
        }
        for (MarketingRule rule : legacy) {
            if (seen.add(rule.getId())) {
                sent += marketingCampaignService.dispatchRule(rule);
            }
        }
        return sent;
    }

    private int runBirthdayTriggers() {
        int fired = 0;
        for (Organization org : organizationRepository.findAll()) {
            List<UUID> customerIds = appointmentRepository.findDistinctCustomerIdsByOrganizationId(org.getId());
            for (UUID customerId : customerIds) {
                Customer customer = customerRepository.findById(customerId).orElse(null);
                if (customer == null || !MarketingAutomationService.isBirthdayToday(customer)) {
                    continue;
                }
                fired += marketingAutomationService.fire(MarketingEvent.of(
                        "BIRTHDAY",
                        org.getId(),
                        customerId,
                        null,
                        null,
                        customer.getFavoriteBarber() != null ? customer.getFavoriteBarber().getId() : null,
                        null,
                        customer.getTotalVisits()
                ));
            }
        }
        return fired;
    }

    private int runMembershipExpiringTriggers() {
        int fired = 0;
        List<MarketingRule> rules = marketingRuleRepository.findByIsActiveTrueAndTriggerType("MEMBERSHIP_EXPIRING");
        Set<UUID> orgs = new HashSet<>();
        for (MarketingRule rule : rules) {
            orgs.add(rule.getOrganization().getId());
        }
        for (UUID orgId : orgs) {
            int days = rules.stream()
                    .filter(r -> r.getOrganization().getId().equals(orgId))
                    .map(r -> r.getDaysThreshold() != null ? r.getDaysThreshold() : 7)
                    .max(Integer::compareTo)
                    .orElse(7);
            List<UUID> customerIds = appointmentRepository.findDistinctCustomerIdsByOrganizationId(orgId);
            for (UUID customerId : customerIds) {
                CustomerMembership membership = customerMembershipRepository
                        .findFirstByCustomerIdAndStatusOrderByExpiresAtDesc(customerId, "ACTIVE")
                        .orElse(null);
                if (!MarketingAutomationService.membershipExpiringWithin(membership, days)) {
                    continue;
                }
                Customer customer = customerRepository.findById(customerId).orElse(null);
                fired += marketingAutomationService.fire(MarketingEvent.of(
                        "MEMBERSHIP_EXPIRING",
                        orgId,
                        customerId,
                        null,
                        null,
                        customer != null && customer.getFavoriteBarber() != null
                                ? customer.getFavoriteBarber().getId() : null,
                        null,
                        customer != null ? customer.getTotalVisits() : null
                ));
            }
        }
        return fired;
    }
}
