package com.barbershop.analytics;

import com.barbershop.domain.PosOrder;
import com.barbershop.inventory.PurchaseOrderRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.ExpenseRepository;
import com.barbershop.repository.PosOrderRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class FinancePeriodAggregatorTest {

    @Mock private PosOrderRepository posOrderRepository;
    @Mock private PurchaseOrderRepository purchaseOrderRepository;
    @Mock private ExpenseRepository expenseRepository;
    @Mock private BranchRepository branchRepository;

    @InjectMocks
    private FinancePeriodAggregator aggregator;

    @Test
    void aggregateBranchSalesSumsOrders() {
        UUID branchId = UUID.randomUUID();
        ZonedDateTime start = ZonedDateTime.now().minusDays(7);
        ZonedDateTime end = ZonedDateTime.now();

        PosOrder order = PosOrder.builder()
                .subtotalEtb(new BigDecimal("100"))
                .tipEtb(new BigDecimal("10"))
                .discountEtb(BigDecimal.ZERO)
                .taxEtb(new BigDecimal("15"))
                .totalEtb(new BigDecimal("125"))
                .build();

        when(posOrderRepository.findPaidOrdersInPeriod(eq(branchId), any(), any()))
                .thenReturn(List.of(order));

        var totals = aggregator.aggregateBranchSales(branchId, start, end);
        assertEquals(0, new BigDecimal("110").compareTo(totals.getGrossRevenueEtb()));
        assertEquals(0, new BigDecimal("15").compareTo(totals.getTaxEtb()));
        assertEquals(0, new BigDecimal("125").compareTo(totals.getNetRevenueEtb()));
        assertEquals(1, totals.getOrderCount());
    }
}
