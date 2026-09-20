package com.barbershop.marketing;

import java.math.BigDecimal;
import java.util.UUID;

/** Context for evaluating a marketing trigger against rule conditions. */
public record MarketingEvent(
        String trigger,
        UUID organizationId,
        UUID customerId,
        UUID branchId,
        UUID serviceId,
        UUID barberId,
        BigDecimal spendEtb,
        Integer visitCount
) {
    public static MarketingEvent of(
            String trigger,
            UUID organizationId,
            UUID customerId,
            UUID branchId,
            UUID serviceId,
            UUID barberId,
            BigDecimal spendEtb,
            Integer visitCount
    ) {
        return new MarketingEvent(
                trigger,
                organizationId,
                customerId,
                branchId,
                serviceId,
                barberId,
                spendEtb,
                visitCount
        );
    }
}
