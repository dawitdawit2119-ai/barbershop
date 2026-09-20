package com.barbershop.analytics;

import com.barbershop.domain.PosOrder;
import com.barbershop.inventory.PurchaseOrder;
import com.barbershop.inventory.PurchaseOrderRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.ExpenseRepository;
import com.barbershop.repository.PosOrderRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

/**
 * Single source of truth for period sales / expense totals used by PnL and
 * internal tax-related records. Not a general ledger.
 */
@Service
@RequiredArgsConstructor
public class FinancePeriodAggregator {

    private final PosOrderRepository posOrderRepository;
    private final PurchaseOrderRepository purchaseOrderRepository;
    private final ExpenseRepository expenseRepository;
    private final BranchRepository branchRepository;

    @Data
    @Builder
    public static class SalesTotals {
        private BigDecimal grossRevenueEtb;
        private BigDecimal tipsEtb;
        private BigDecimal discountsEtb;
        private BigDecimal taxEtb;
        private BigDecimal netRevenueEtb;
        private BigDecimal estimatedCommissionsEtb;
        private int orderCount;

        public static SalesTotals empty() {
            return SalesTotals.builder()
                    .grossRevenueEtb(BigDecimal.ZERO)
                    .tipsEtb(BigDecimal.ZERO)
                    .discountsEtb(BigDecimal.ZERO)
                    .taxEtb(BigDecimal.ZERO)
                    .netRevenueEtb(BigDecimal.ZERO)
                    .estimatedCommissionsEtb(BigDecimal.ZERO)
                    .orderCount(0)
                    .build();
        }

        public SalesTotals add(SalesTotals other) {
            return SalesTotals.builder()
                    .grossRevenueEtb(grossRevenueEtb.add(other.grossRevenueEtb))
                    .tipsEtb(tipsEtb.add(other.tipsEtb))
                    .discountsEtb(discountsEtb.add(other.discountsEtb))
                    .taxEtb(taxEtb.add(other.taxEtb))
                    .netRevenueEtb(netRevenueEtb.add(other.netRevenueEtb))
                    .estimatedCommissionsEtb(estimatedCommissionsEtb.add(other.estimatedCommissionsEtb))
                    .orderCount(orderCount + other.orderCount)
                    .build();
        }
    }

    public static ZonedDateTime toExclusiveEnd(LocalDate inclusiveEnd) {
        return inclusiveEnd.plusDays(1).atStartOfDay(ZoneId.systemDefault());
    }

    public static ZonedDateTime toInclusiveStart(LocalDate start) {
        return start.atStartOfDay(ZoneId.systemDefault());
    }

    public SalesTotals aggregateBranchSales(UUID branchId, ZonedDateTime start, ZonedDateTime end) {
        return fromOrders(posOrderRepository.findPaidOrdersInPeriod(branchId, start, end));
    }

    public SalesTotals aggregateOrganizationSales(UUID organizationId, ZonedDateTime start, ZonedDateTime end) {
        SalesTotals totals = SalesTotals.empty();
        for (var branch : branchRepository.findByOrganizationIdAndIsActiveTrue(organizationId)) {
            totals = totals.add(aggregateBranchSales(branch.getId(), start, end));
        }
        return totals;
    }

    public BigDecimal procurementCosts(UUID branchId, ZonedDateTime start, ZonedDateTime end) {
        return purchaseOrderRepository.findByBranchIdAndStatusAndReceivedAtBetween(
                        branchId, "RECEIVED", start, end).stream()
                .map(PurchaseOrder::getTotalCostEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    public BigDecimal organizationExpenses(UUID organizationId, LocalDate start, LocalDate end) {
        return expenseRepository.sumAll(organizationId, start, end);
    }

    public BigDecimal deductibleExpenses(UUID organizationId, LocalDate start, LocalDate end) {
        return expenseRepository.sumDeductible(organizationId, start, end);
    }

    public BigDecimal branchExpenses(UUID organizationId, UUID branchId, LocalDate start, LocalDate end) {
        return expenseRepository
                .findByOrganizationIdAndExpenseDateBetweenOrderByExpenseDateDesc(organizationId, start, end)
                .stream()
                .filter(e -> e.getBranch() != null && e.getBranch().getId().equals(branchId))
                .map(e -> e.getAmountEtb() != null ? e.getAmountEtb() : BigDecimal.ZERO)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    private SalesTotals fromOrders(List<PosOrder> orders) {
        BigDecimal gross = BigDecimal.ZERO;
        BigDecimal tips = BigDecimal.ZERO;
        BigDecimal discounts = BigDecimal.ZERO;
        BigDecimal tax = BigDecimal.ZERO;
        BigDecimal net = BigDecimal.ZERO;
        BigDecimal commissions = BigDecimal.ZERO;

        for (PosOrder order : orders) {
            BigDecimal tip = order.getTipEtb() != null ? order.getTipEtb() : BigDecimal.ZERO;
            BigDecimal discount = order.getDiscountEtb() != null ? order.getDiscountEtb() : BigDecimal.ZERO;
            BigDecimal subtotal = order.getSubtotalEtb() != null ? order.getSubtotalEtb() : BigDecimal.ZERO;
            BigDecimal orderTax = order.getTaxEtb() != null ? order.getTaxEtb() : BigDecimal.ZERO;
            BigDecimal total = order.getTotalEtb() != null ? order.getTotalEtb() : BigDecimal.ZERO;

            gross = gross.add(subtotal.add(tip));
            tips = tips.add(tip);
            discounts = discounts.add(discount);
            tax = tax.add(orderTax);
            net = net.add(total);

            if (order.getBarber() != null && order.getBarber().getCommissionRate() != null) {
                commissions = commissions.add(total
                        .multiply(order.getBarber().getCommissionRate())
                        .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP));
            }
        }

        return SalesTotals.builder()
                .grossRevenueEtb(gross)
                .tipsEtb(tips)
                .discountsEtb(discounts)
                .taxEtb(tax)
                .netRevenueEtb(net)
                .estimatedCommissionsEtb(commissions.setScale(2, RoundingMode.HALF_UP))
                .orderCount(orders.size())
                .build();
    }
}
