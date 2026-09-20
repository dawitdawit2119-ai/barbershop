package com.barbershop.crm;

import com.barbershop.domain.Customer;

import java.time.ZonedDateTime;
import java.time.temporal.ChronoUnit;

/**
 * Single segment definition shared by CRM analytics and marketing campaigns.
 * <p>
 * Priority: VIP → NEW → INACTIVE → AT_RISK → REGULAR.
 * INACTIVE uses {@code inactiveDays} (CRM default 30; rebooking campaigns may pass rule.daysThreshold).
 */
public final class CustomerSegmentMatcher {

    public static final int DEFAULT_INACTIVE_DAYS = 30;

    private CustomerSegmentMatcher() {}

    public static String resolve(
            int visits,
            ZonedDateTime lastVisit,
            int cancellations,
            int noShows,
            String loyaltyTier,
            int inactiveDays
    ) {
        int threshold = inactiveDays > 0 ? inactiveDays : DEFAULT_INACTIVE_DAYS;

        if ("VIP".equalsIgnoreCase(loyaltyTier) || visits >= 10) {
            return "VIP";
        }
        if (visits <= 1) {
            return "NEW";
        }
        if (isInactive(lastVisit, threshold)) {
            return "INACTIVE";
        }
        if (cancellations + noShows >= 3) {
            return "AT_RISK";
        }
        return "REGULAR";
    }

    public static String resolve(Customer customer, String loyaltyTier, int inactiveDays) {
        int visits = customer.getTotalVisits() != null ? customer.getTotalVisits() : 0;
        int cancellations = customer.getCancellationCount() != null ? customer.getCancellationCount() : 0;
        int noShows = customer.getNoShowCount() != null ? customer.getNoShowCount() : 0;
        return resolve(visits, customer.getLastVisitAt(), cancellations, noShows, loyaltyTier, inactiveDays);
    }

    /** Whether a customer belongs in the campaign target segment. */
    public static boolean matchesTarget(
            String targetSegment,
            int visits,
            ZonedDateTime lastVisit,
            int cancellations,
            int noShows,
            String loyaltyTier,
            int inactiveDays
    ) {
        String target = targetSegment == null || targetSegment.isBlank()
                ? "INACTIVE"
                : targetSegment.trim().toUpperCase();
        if ("ALL".equals(target)) {
            return true;
        }
        String resolved = resolve(visits, lastVisit, cancellations, noShows, loyaltyTier, inactiveDays);
        return target.equals(resolved);
    }

    public static boolean matchesTarget(String targetSegment, Customer customer, String loyaltyTier, int inactiveDays) {
        int visits = customer.getTotalVisits() != null ? customer.getTotalVisits() : 0;
        int cancellations = customer.getCancellationCount() != null ? customer.getCancellationCount() : 0;
        int noShows = customer.getNoShowCount() != null ? customer.getNoShowCount() : 0;
        return matchesTarget(
                targetSegment, visits, customer.getLastVisitAt(), cancellations, noShows, loyaltyTier, inactiveDays);
    }

    public static boolean isInactive(ZonedDateTime lastVisit, int inactiveDays) {
        if (lastVisit == null) {
            return true;
        }
        return ChronoUnit.DAYS.between(lastVisit, ZonedDateTime.now()) > inactiveDays;
    }

    public static String description(String segment) {
        return switch (segment == null ? "" : segment.toUpperCase()) {
            case "VIP" -> "High-value repeat customers";
            case "REGULAR" -> "Steady returning customers";
            case "NEW" -> "First-time or early customers";
            case "INACTIVE" -> "No visit in 30+ days";
            case "AT_RISK" -> "High cancellations or no-shows";
            case "ALL" -> "Entire customer base with visit history";
            default -> "Customer segment";
        };
    }
}
