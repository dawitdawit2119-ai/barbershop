package com.barbershop.crm;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.Customer;
import com.barbershop.domain.PosOrder;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.PosOrderRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.LoyaltyService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.ZonedDateTime;
import java.util.*;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class CrmAnalyticsService {

    private final CustomerRepository customerRepository;
    private final AppointmentRepository appointmentRepository;
    private final PosOrderRepository posOrderRepository;
    private final LoyaltyService loyaltyService;
    private final TenantAccessService tenantAccessService;

    @Data
    @Builder
    public static class CustomerProfile {
        private UUID id;
        private String fullName;
        private String phone;
        private int totalVisits;
        private BigDecimal averageSpendEtb;
        private BigDecimal lifetimeValueEtb;
        private String favoriteBarberName;
        private String favoriteServiceName;
        private ZonedDateTime lastVisitAt;
        private int cancellationCount;
        private int noShowCount;
        private String segment;
        private String loyaltyTier;
        private int loyaltyPoints;
    }

    @Data
    @Builder
    public static class SegmentSummary {
        private String segment;
        private int count;
        private String description;
    }

    @Transactional(readOnly = true)
    public List<CustomerProfile> listCustomers(AuthenticatedUser authUser) {
        UUID orgId = tenantAccessService.requireOrganizationId(authUser);
        List<UUID> customerIds = appointmentRepository.findDistinctCustomerIdsByOrganizationId(orgId);
        return customerIds.stream()
                .map(id -> buildProfile(id, orgId))
                .sorted(Comparator.comparing(CustomerProfile::getLifetimeValueEtb).reversed())
                .toList();
    }

    @Transactional(readOnly = true)
    public CustomerProfile getCustomerProfile(AuthenticatedUser authUser, UUID customerId) {
        UUID orgId = tenantAccessService.requireOrganizationId(authUser);
        assertCustomerInOrganization(customerId, orgId);
        return buildProfile(customerId, orgId);
    }

    @Transactional(readOnly = true)
    public List<SegmentSummary> getSegments(AuthenticatedUser authUser) {
        List<CustomerProfile> profiles = listCustomers(authUser);
        Map<String, Long> counts = profiles.stream()
                .collect(Collectors.groupingBy(CustomerProfile::getSegment, Collectors.counting()));

        return List.of(
                segment("VIP", counts, CustomerSegmentMatcher.description("VIP")),
                segment("REGULAR", counts, CustomerSegmentMatcher.description("REGULAR")),
                segment("NEW", counts, CustomerSegmentMatcher.description("NEW")),
                segment("INACTIVE", counts, CustomerSegmentMatcher.description("INACTIVE")),
                segment("AT_RISK", counts, CustomerSegmentMatcher.description("AT_RISK"))
        );
    }

    @Transactional(readOnly = true)
    public List<CustomerProfile> listCustomersInSegment(AuthenticatedUser authUser, String segment) {
        String target = segment == null ? "" : segment.trim().toUpperCase();
        return listCustomers(authUser).stream()
                .filter(p -> "ALL".equals(target) || target.equals(p.getSegment()))
                .toList();
    }

    private CustomerProfile buildProfile(UUID customerId, UUID orgId) {
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));

        List<PosOrder> orders = posOrderRepository.findByCustomerIdAndBranchOrganizationId(customerId, orgId);
        BigDecimal ltv = orders.stream()
                .map(PosOrder::getTotalEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        List<Appointment> completed = appointmentRepository
                .findByCustomerIdAndBranchOrganizationIdAndStatus(customerId, orgId, "COMPLETED");

        String favoriteBarber = completed.stream()
                .collect(Collectors.groupingBy(a -> a.getBarber().getFullName(), Collectors.counting()))
                .entrySet().stream()
                .max(Map.Entry.comparingByValue())
                .map(Map.Entry::getKey)
                .orElse(null);

        String favoriteService = completed.stream()
                .filter(a -> a.getService() != null)
                .collect(Collectors.groupingBy(a -> a.getService().getName(), Collectors.counting()))
                .entrySet().stream()
                .max(Map.Entry.comparingByValue())
                .map(Map.Entry::getKey)
                .orElse(null);

        ZonedDateTime lastVisit = customer.getLastVisitAt();
        if (lastVisit == null && !completed.isEmpty()) {
            lastVisit = completed.stream()
                    .map(Appointment::getStartTime)
                    .max(Comparator.naturalOrder())
                    .orElse(null);
        }

        int visits = customer.getTotalVisits() != null ? customer.getTotalVisits() : completed.size();
        BigDecimal avgSpend = customer.getAverageSpendEtb();
        if ((avgSpend == null || avgSpend.compareTo(BigDecimal.ZERO) == 0) && !orders.isEmpty()) {
            avgSpend = ltv.divide(BigDecimal.valueOf(orders.size()), 2, RoundingMode.HALF_UP);
        }

        List<LoyaltyService.LoyaltySummary> loyaltyAccounts = loyaltyService.getCustomerLoyalty(customerId);
        LoyaltyService.LoyaltySummary loyalty = loyaltyAccounts.isEmpty()
                ? LoyaltyService.LoyaltySummary.builder().vipTier("STANDARD").pointsBalance(0).build()
                : loyaltyAccounts.get(0);

        return CustomerProfile.builder()
                .id(customerId)
                .fullName(customer.getFullName())
                .phone(customer.getPhone())
                .totalVisits(visits)
                .averageSpendEtb(avgSpend != null ? avgSpend : BigDecimal.ZERO)
                .lifetimeValueEtb(ltv)
                .favoriteBarberName(favoriteBarber)
                .favoriteServiceName(favoriteService)
                .lastVisitAt(lastVisit)
                .cancellationCount(customer.getCancellationCount() != null ? customer.getCancellationCount() : 0)
                .noShowCount(customer.getNoShowCount() != null ? customer.getNoShowCount() : 0)
                .segment(CustomerSegmentMatcher.resolve(
                        visits,
                        lastVisit,
                        customer.getCancellationCount() != null ? customer.getCancellationCount() : 0,
                        customer.getNoShowCount() != null ? customer.getNoShowCount() : 0,
                        loyalty.getVipTier(),
                        CustomerSegmentMatcher.DEFAULT_INACTIVE_DAYS))
                .loyaltyTier(loyalty.getVipTier())
                .loyaltyPoints(loyalty.getPointsBalance())
                .build();
    }

    private void assertCustomerInOrganization(UUID customerId, UUID orgId) {
        if (!appointmentRepository.existsByCustomerIdAndBranchOrganizationId(customerId, orgId)) {
            throw new IllegalArgumentException("Customer has no history with this organization");
        }
    }

    private SegmentSummary segment(String name, Map<String, Long> counts, String description) {
        return SegmentSummary.builder()
                .segment(name)
                .count(counts.getOrDefault(name, 0L).intValue())
                .description(description)
                .build();
    }
}
