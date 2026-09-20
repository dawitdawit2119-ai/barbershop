package com.barbershop.marketing;

import java.util.List;
import java.util.Set;

/** Bounded marketing vocabulary — triggers, actions, and condition keys. */
public final class MarketingCatalog {

    public static final Set<String> TRIGGERS = Set.of(
            "CUSTOMER_INACTIVE",
            "BIRTHDAY",
            "APPOINTMENT_COMPLETED",
            "MEMBERSHIP_EXPIRING",
            "LOYALTY_MILESTONE",
            "NEW_CUSTOMER",
            "ABANDONED_BOOKING"
    );

    public static final Set<String> ACTIONS = Set.of(
            "PUSH",
            "SMS",
            "WHATSAPP",
            "EMAIL",
            "LOYALTY_REWARD"
    );

    public static final Set<String> MESSAGE_CHANNELS = Set.of("PUSH", "SMS", "WHATSAPP", "EMAIL");

    public static final Set<String> SEGMENTS = Set.of(
            "INACTIVE", "AT_RISK", "VIP", "REGULAR", "NEW", "ALL"
    );

    private MarketingCatalog() {}

    /** Map legacy rule_type → trigger. */
    public static String triggerFromLegacy(String ruleType) {
        if (ruleType == null || ruleType.isBlank()) return "CUSTOMER_INACTIVE";
        return switch (ruleType.trim().toUpperCase()) {
            case "REBOOKING_REMINDER", "CUSTOMER_INACTIVE" -> "CUSTOMER_INACTIVE";
            case "BIRTHDAY_OFFER", "BIRTHDAY" -> "BIRTHDAY";
            case "VIP_REWARD", "LOYALTY_MILESTONE" -> "LOYALTY_MILESTONE";
            case "APPOINTMENT_COMPLETED" -> "APPOINTMENT_COMPLETED";
            case "MEMBERSHIP_EXPIRING" -> "MEMBERSHIP_EXPIRING";
            case "NEW_CUSTOMER" -> "NEW_CUSTOMER";
            case "ABANDONED_BOOKING" -> "ABANDONED_BOOKING";
            default -> ruleType.trim().toUpperCase();
        };
    }

    /** Legacy rule_type stored for older clients. */
    public static String legacyRuleType(String trigger) {
        return switch (trigger == null ? "" : trigger.toUpperCase()) {
            case "CUSTOMER_INACTIVE" -> "REBOOKING_REMINDER";
            case "BIRTHDAY" -> "BIRTHDAY_OFFER";
            case "LOYALTY_MILESTONE" -> "VIP_REWARD";
            default -> trigger != null ? trigger.toUpperCase() : "REBOOKING_REMINDER";
        };
    }

    public static List<String> triggerList() {
        return List.copyOf(TRIGGERS);
    }

    public static List<String> actionList() {
        return List.copyOf(ACTIONS);
    }
}
