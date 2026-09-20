package com.barbershop.crm;

import com.barbershop.domain.Customer;
import org.junit.jupiter.api.Test;

import java.time.ZonedDateTime;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class CustomerSegmentMatcherTest {

    @Test
    void inactive_overThirtyDays() {
        String segment = CustomerSegmentMatcher.resolve(
                5,
                ZonedDateTime.now().minusDays(45),
                0,
                0,
                "STANDARD",
                30);
        assertEquals("INACTIVE", segment);
    }

    @Test
    void campaignInactive_usesRuleThreshold() {
        Customer customer = Customer.builder()
                .totalVisits(4)
                .lastVisitAt(ZonedDateTime.now().minusDays(25))
                .cancellationCount(0)
                .noShowCount(0)
                .build();

        assertFalse(CustomerSegmentMatcher.matchesTarget(
                "INACTIVE", customer, "STANDARD", 30));
        assertTrue(CustomerSegmentMatcher.matchesTarget(
                "INACTIVE", customer, "STANDARD", 21));
    }

    @Test
    void vip_fromLoyaltyOrVisits() {
        assertEquals("VIP", CustomerSegmentMatcher.resolve(
                3, ZonedDateTime.now(), 0, 0, "VIP", 30));
        assertEquals("VIP", CustomerSegmentMatcher.resolve(
                12, ZonedDateTime.now(), 0, 0, "STANDARD", 30));
    }

    @Test
    void all_matchesEveryone() {
        assertTrue(CustomerSegmentMatcher.matchesTarget(
                "ALL", 2, ZonedDateTime.now(), 0, 0, "STANDARD", 30));
    }
}
