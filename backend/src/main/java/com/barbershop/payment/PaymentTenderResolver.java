package com.barbershop.payment;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.List;
import java.util.Objects;
import java.util.stream.Collectors;

public final class PaymentTenderResolver {

    private static final BigDecimal TOLERANCE = new BigDecimal("0.05");

    private PaymentTenderResolver() {}

    public static void validateSum(List<TenderLine> tenders, BigDecimal expected) {
        if (tenders == null || tenders.isEmpty()) {
            return;
        }
        BigDecimal sum = tenders.stream()
                .map(t -> t.getAmount() != null ? t.getAmount() : BigDecimal.ZERO)
                .reduce(BigDecimal.ZERO, BigDecimal::add)
                .setScale(2, RoundingMode.HALF_UP);
        BigDecimal target = (expected != null ? expected : BigDecimal.ZERO)
                .setScale(2, RoundingMode.HALF_UP);
        if (sum.subtract(target).abs().compareTo(TOLERANCE) > 0) {
            throw new IllegalArgumentException(
                    "Tender sum " + sum + " does not match expected " + target);
        }
    }

    /**
     * Resolves stored payment method from optional tenders.
     * Multiple tenders → "SPLIT"; single tender → that method; none → fallback.
     */
    public static String resolvePaymentMethod(String fallback, List<TenderLine> tenders) {
        if (tenders == null || tenders.isEmpty()) {
            return fallback != null && !fallback.isBlank() ? fallback : "CASH";
        }
        if (tenders.size() == 1) {
            String method = tenders.get(0).getMethod();
            if (method != null && !method.isBlank()) {
                return method.trim();
            }
            return fallback != null && !fallback.isBlank() ? fallback : "CASH";
        }
        return "SPLIT";
    }

    /** Alternate label joining distinct methods (e.g. CASH+TELEBIRR). */
    public static String joinMethods(List<TenderLine> tenders) {
        if (tenders == null || tenders.isEmpty()) {
            return "CASH";
        }
        return tenders.stream()
                .map(TenderLine::getMethod)
                .filter(Objects::nonNull)
                .map(String::trim)
                .filter(m -> !m.isEmpty())
                .distinct()
                .collect(Collectors.joining("+"));
    }

    public static BigDecimal cashPortion(List<TenderLine> tenders, String paymentMethod, BigDecimal total) {
        if (tenders != null && !tenders.isEmpty()) {
            return tenders.stream()
                    .filter(t -> t.getMethod() != null && "CASH".equalsIgnoreCase(t.getMethod()))
                    .map(t -> t.getAmount() != null ? t.getAmount() : BigDecimal.ZERO)
                    .reduce(BigDecimal.ZERO, BigDecimal::add);
        }
        if (paymentMethod != null && "CASH".equalsIgnoreCase(paymentMethod)) {
            return total != null ? total : BigDecimal.ZERO;
        }
        return BigDecimal.ZERO;
    }
}
