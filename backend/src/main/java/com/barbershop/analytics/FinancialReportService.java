package com.barbershop.analytics;

import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BranchRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class FinancialReportService {

    private final BranchRepository branchRepository;
    private final FinancePeriodAggregator aggregator;
    private final TenantAccessService tenantAccessService;

    @Data
    @Builder
    public static class BranchPnLReport {
        private UUID branchId;
        private String branchName;
        private ZonedDateTime periodStart;
        private ZonedDateTime periodEnd;
        private BigDecimal grossRevenueEtb;
        private BigDecimal tipsEtb;
        private BigDecimal discountsEtb;
        private BigDecimal taxEtb;
        private BigDecimal netRevenueEtb;
        private BigDecimal procurementCostsEtb;
        private BigDecimal operatingExpensesEtb;
        private BigDecimal estimatedCommissionsEtb;
        private BigDecimal estimatedProfitEtb;
        private int orderCount;
    }

    @Data
    @Builder
    public static class OrganizationFinancialSummary {
        private BigDecimal grossRevenueEtb;
        private BigDecimal tipsEtb;
        private BigDecimal discountsEtb;
        private BigDecimal taxEtb;
        private BigDecimal netRevenueEtb;
        private BigDecimal procurementCostsEtb;
        private BigDecimal operatingExpensesEtb;
        private BigDecimal estimatedCommissionsEtb;
        private BigDecimal estimatedProfitEtb;
        private List<BranchPnLReport> branches;
    }

    @Transactional(readOnly = true)
    public OrganizationFinancialSummary getOrganizationSummary(AuthenticatedUser authUser,
                                                                ZonedDateTime start,
                                                                ZonedDateTime end) {
        UUID orgId = tenantAccessService.requireOrganizationId(authUser);
        List<BranchPnLReport> branches = branchRepository.findByOrganizationIdAndIsActiveTrue(orgId).stream()
                .map(branch -> getBranchPnL(authUser, branch.getId(), start, end))
                .toList();

        LocalDate dStart = start.toLocalDate();
        LocalDate dEnd = end.toLocalDate().minusDays(1);
        BigDecimal orgExpenses = aggregator.organizationExpenses(orgId, dStart, dEnd);
        BigDecimal branchProfit = sum(branches, BranchPnLReport::getEstimatedProfitEtb);

        return OrganizationFinancialSummary.builder()
                .grossRevenueEtb(sum(branches, BranchPnLReport::getGrossRevenueEtb))
                .tipsEtb(sum(branches, BranchPnLReport::getTipsEtb))
                .discountsEtb(sum(branches, BranchPnLReport::getDiscountsEtb))
                .taxEtb(sum(branches, BranchPnLReport::getTaxEtb))
                .netRevenueEtb(sum(branches, BranchPnLReport::getNetRevenueEtb))
                .procurementCostsEtb(sum(branches, BranchPnLReport::getProcurementCostsEtb))
                .operatingExpensesEtb(orgExpenses)
                .estimatedCommissionsEtb(sum(branches, BranchPnLReport::getEstimatedCommissionsEtb))
                .estimatedProfitEtb(branchProfit.subtract(orgExpenses).setScale(2, RoundingMode.HALF_UP))
                .branches(branches)
                .build();
    }

    @Transactional(readOnly = true)
    public BranchPnLReport getBranchPnL(AuthenticatedUser authUser, UUID branchId,
                                        ZonedDateTime start, ZonedDateTime end) {
        var branch = tenantAccessService.requireBranchAccess(authUser, branchId);
        var sales = aggregator.aggregateBranchSales(branchId, start, end);
        BigDecimal procurement = aggregator.procurementCosts(branchId, start, end);

        LocalDate dStart = start.toLocalDate();
        LocalDate dEnd = end.toLocalDate().minusDays(1);
        BigDecimal branchExpenses = aggregator.branchExpenses(branch.getOrganization().getId(), branchId, dStart, dEnd);

        BigDecimal profit = sales.getNetRevenueEtb()
                .subtract(procurement)
                .subtract(sales.getEstimatedCommissionsEtb())
                .subtract(branchExpenses);

        return BranchPnLReport.builder()
                .branchId(branchId)
                .branchName(branch.getName())
                .periodStart(start)
                .periodEnd(end)
                .grossRevenueEtb(sales.getGrossRevenueEtb())
                .tipsEtb(sales.getTipsEtb())
                .discountsEtb(sales.getDiscountsEtb())
                .taxEtb(sales.getTaxEtb())
                .netRevenueEtb(sales.getNetRevenueEtb())
                .procurementCostsEtb(procurement)
                .operatingExpensesEtb(branchExpenses)
                .estimatedCommissionsEtb(sales.getEstimatedCommissionsEtb())
                .estimatedProfitEtb(profit.setScale(2, RoundingMode.HALF_UP))
                .orderCount(sales.getOrderCount())
                .build();
    }

    private BigDecimal sum(List<BranchPnLReport> branches,
                           java.util.function.Function<BranchPnLReport, BigDecimal> extractor) {
        return branches.stream().map(extractor).reduce(BigDecimal.ZERO, BigDecimal::add);
    }
}
