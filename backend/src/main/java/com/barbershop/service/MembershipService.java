package com.barbershop.service;

import com.barbershop.domain.Customer;
import com.barbershop.domain.CustomerMembership;
import com.barbershop.domain.Membership;
import com.barbershop.repository.CustomerMembershipRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.MembershipRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class MembershipService {

    private final MembershipRepository membershipRepository;
    private final CustomerMembershipRepository customerMembershipRepository;
    private final CustomerRepository customerRepository;

    @Data
    @Builder
    public static class MembershipPlan {
        private UUID id;
        private String name;
        private BigDecimal monthlyPriceEtb;
        private int haircutsAllowed;
        private int beardTrimsAllowed;
        private BigDecimal productDiscountPct;
    }

    @Data
    @Builder
    public static class CustomerMembershipSummary {
        private UUID id;
        private UUID membershipId;
        private String planName;
        private int remainingHaircuts;
        private int remainingBeardTrims;
        private ZonedDateTime expiresAt;
        private String status;
        private BigDecimal productDiscountPct;
    }

    @Data
    @Builder
    public static class MembershipCreditResult {
        private boolean applied;
        private BigDecimal discountEtb;
        private String creditType;
        private int remainingHaircuts;
        private int remainingBeardTrims;
    }

    @Transactional(readOnly = true)
    public List<MembershipPlan> listActivePlans() {
        return membershipRepository.findByIsActiveTrueOrderByMonthlyPriceEtbAsc().stream()
                .map(this::toPlan)
                .toList();
    }

    @Transactional(readOnly = true)
    public CustomerMembershipSummary getActiveMembership(UUID customerId) {
        return customerMembershipRepository.findFirstByCustomerIdAndStatusOrderByExpiresAtDesc(customerId, "ACTIVE")
                .filter(this::isUsable)
                .map(this::toSummary)
                .orElse(null);
    }

    @Transactional
    public CustomerMembershipSummary subscribe(UUID customerId, UUID membershipId) {
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        Membership plan = membershipRepository.findById(membershipId)
                .orElseThrow(() -> new IllegalArgumentException("Membership plan not found"));

        if (!Boolean.TRUE.equals(plan.getIsActive())) {
            throw new IllegalStateException("Membership plan is not active");
        }

        customerMembershipRepository.findByCustomerIdAndStatusOrderByExpiresAtDesc(customerId, "ACTIVE")
                .stream()
                .filter(this::isUsable)
                .forEach(existing -> {
                    existing.setStatus("CANCELLED");
                    customerMembershipRepository.save(existing);
                });

        CustomerMembership subscription = CustomerMembership.builder()
                .customer(customer)
                .membership(plan)
                .remainingHaircuts(plan.getHaircutsAllowed())
                .remainingBeardTrims(plan.getBeardTrimsAllowed())
                .expiresAt(ZonedDateTime.now().plusDays(30))
                .status("ACTIVE")
                .build();

        return toSummary(customerMembershipRepository.save(subscription));
    }

    @Transactional
    public MembershipCreditResult tryApplyCredit(UUID customerId, String serviceName, BigDecimal servicePrice) {
        CustomerMembership active = customerMembershipRepository
                .findFirstByCustomerIdAndStatusOrderByExpiresAtDesc(customerId, "ACTIVE")
                .filter(this::isUsable)
                .orElse(null);

        if (active == null) {
            return MembershipCreditResult.builder()
                    .applied(false)
                    .discountEtb(BigDecimal.ZERO)
                    .build();
        }

        boolean isBeardService = serviceName != null && serviceName.toLowerCase().contains("beard");

        if (isBeardService && active.getRemainingBeardTrims() > 0) {
            active.setRemainingBeardTrims(active.getRemainingBeardTrims() - 1);
            customerMembershipRepository.save(active);
            return MembershipCreditResult.builder()
                    .applied(true)
                    .discountEtb(servicePrice)
                    .creditType("BEARD_TRIM")
                    .remainingHaircuts(active.getRemainingHaircuts())
                    .remainingBeardTrims(active.getRemainingBeardTrims())
                    .build();
        }

        if (!isBeardService && active.getRemainingHaircuts() > 0) {
            active.setRemainingHaircuts(active.getRemainingHaircuts() - 1);
            customerMembershipRepository.save(active);
            return MembershipCreditResult.builder()
                    .applied(true)
                    .discountEtb(servicePrice)
                    .creditType("HAIRCUT")
                    .remainingHaircuts(active.getRemainingHaircuts())
                    .remainingBeardTrims(active.getRemainingBeardTrims())
                    .build();
        }

        return MembershipCreditResult.builder()
                .applied(false)
                .discountEtb(BigDecimal.ZERO)
                .remainingHaircuts(active.getRemainingHaircuts())
                .remainingBeardTrims(active.getRemainingBeardTrims())
                .build();
    }

    @Transactional
    public CustomerMembershipSummary renew(UUID customerId) {
        CustomerMembership active = customerMembershipRepository
                .findFirstByCustomerIdAndStatusOrderByExpiresAtDesc(customerId, "ACTIVE")
                .orElseThrow(() -> new IllegalStateException("No active membership to renew"));

        Membership plan = active.getMembership();
        active.setRemainingHaircuts(plan.getHaircutsAllowed());
        active.setRemainingBeardTrims(plan.getBeardTrimsAllowed());
        active.setExpiresAt(ZonedDateTime.now().plusDays(30));
        active.setStatus("ACTIVE");
        return toSummary(customerMembershipRepository.save(active));
    }

    @Scheduled(cron = "0 30 0 * * *")
    @Transactional
    public void expireMemberships() {
        customerMembershipRepository.findAll().stream()
                .filter(m -> "ACTIVE".equals(m.getStatus()))
                .filter(m -> m.getExpiresAt().isBefore(ZonedDateTime.now()))
                .forEach(m -> {
                    m.setStatus("EXPIRED");
                    customerMembershipRepository.save(m);
                });
    }

    private boolean isUsable(CustomerMembership membership) {
        return "ACTIVE".equals(membership.getStatus())
                && membership.getExpiresAt().isAfter(ZonedDateTime.now())
                && (membership.getRemainingHaircuts() > 0 || membership.getRemainingBeardTrims() > 0);
    }

    private MembershipPlan toPlan(Membership plan) {
        return MembershipPlan.builder()
                .id(plan.getId())
                .name(plan.getName())
                .monthlyPriceEtb(plan.getMonthlyPriceEtb())
                .haircutsAllowed(plan.getHaircutsAllowed())
                .beardTrimsAllowed(plan.getBeardTrimsAllowed())
                .productDiscountPct(plan.getProductDiscountPct())
                .build();
    }

    private CustomerMembershipSummary toSummary(CustomerMembership subscription) {
        return CustomerMembershipSummary.builder()
                .id(subscription.getId())
                .membershipId(subscription.getMembership().getId())
                .planName(subscription.getMembership().getName())
                .remainingHaircuts(subscription.getRemainingHaircuts())
                .remainingBeardTrims(subscription.getRemainingBeardTrims())
                .expiresAt(subscription.getExpiresAt())
                .status(subscription.getStatus())
                .productDiscountPct(subscription.getMembership().getProductDiscountPct())
                .build();
    }
}
