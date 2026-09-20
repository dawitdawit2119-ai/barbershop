package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.PricingRule;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.PricingRuleRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.settings.SettingsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.DayOfWeek;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class DynamicPricingService {

    private final ServiceRepository serviceRepository;
    private final BarberRepository barberRepository;
    private final PricingRuleRepository pricingRuleRepository;
    private final SettingsService settingsService;

    @Data
    @Builder
    public static class PriceQuote {
        private String serviceName;
        private BigDecimal basePriceEtb;
        private BigDecimal finalPriceEtb;
        private String pricingReason;
        private List<String> appliedRules;
    }

    public PriceQuote calculatePrice(UUID serviceId, UUID barberId, ZonedDateTime bookingTime) {
        ServiceEntity service = serviceRepository.findById(serviceId)
                .orElseThrow(() -> new IllegalArgumentException("Service not found"));
        Barber barber = (barberId != null) ? barberRepository.findById(barberId).orElse(null) : null;

        UUID orgId = service.getBranch() != null && service.getBranch().getOrganization() != null
                ? service.getBranch().getOrganization().getId()
                : (barber != null && barber.getBranch() != null && barber.getBranch().getOrganization() != null
                ? barber.getBranch().getOrganization().getId()
                : null);

        BigDecimal price = service.getPriceEtb();
        List<String> applied = new ArrayList<>();
        String reason = "NORMAL";

        boolean weekend = isWeekend(bookingTime);
        int hour = bookingTime.getHour();

        if (orgId != null) {
            List<PricingRule> rules = pricingRuleRepository
                    .findByOrganizationIdAndIsActiveTrueOrderByPriorityDesc(orgId);

            for (PricingRule rule : rules) {
                if (!isRuleInWindow(rule, bookingTime)) {
                    continue;
                }
                if (!matchesRule(rule, barber, weekend, hour)) {
                    continue;
                }

                BigDecimal delta = resolveAmount(rule, service.getPriceEtb());
                if ("OFF_PEAK".equals(rule.getRuleType()) || "PROMO".equals(rule.getRuleType())) {
                    price = price.subtract(delta).max(BigDecimal.ZERO);
                } else {
                    price = price.add(delta);
                }
                applied.add(rule.getName());
                reason = rule.getRuleType();
            }

            // Fallback to settings when no seeded rules matched for classic surcharges
            if (applied.isEmpty()) {
                if (weekend) {
                    BigDecimal weekendSurcharge = settingsService.getPricingWeekendSurcharge(orgId);
                    if (weekendSurcharge.compareTo(BigDecimal.ZERO) > 0) {
                        price = price.add(weekendSurcharge);
                        reason = "WEEKEND_PEAK";
                        applied.add("Weekend peak (settings)");
                    }
                }
                if (barber != null && barber.getRating() != null && barber.getRating().doubleValue() >= 4.9) {
                    BigDecimal vip = settingsService.getPricingVipSurcharge(orgId);
                    if (vip.compareTo(BigDecimal.ZERO) > 0) {
                        price = price.add(vip);
                        reason = "VIP_BARBER_PREMIUM";
                        applied.add("VIP barber (settings)");
                    }
                }
                if (hour < 11) {
                    BigDecimal offpeak = settingsService.getPricingOffpeakDiscount(orgId);
                    if (offpeak.compareTo(BigDecimal.ZERO) > 0) {
                        price = price.subtract(offpeak).max(BigDecimal.ZERO);
                        reason = "OFF_PEAK";
                        applied.add("Off-peak discount (settings)");
                    }
                }
            }
        } else {
            // Legacy fallback without org context
            if (weekend) {
                price = price.add(BigDecimal.valueOf(50));
                reason = "WEEKEND_PEAK";
                applied.add("Weekend peak");
            }
            if (barber != null && barber.getRating() != null && barber.getRating().doubleValue() >= 4.9) {
                price = price.add(BigDecimal.valueOf(100));
                reason = "VIP_BARBER_PREMIUM";
                applied.add("VIP barber");
            }
        }

        return PriceQuote.builder()
                .serviceName(service.getName())
                .basePriceEtb(service.getPriceEtb())
                .finalPriceEtb(price)
                .pricingReason(reason)
                .appliedRules(applied)
                .build();
    }

    private boolean matchesRule(PricingRule rule, Barber barber, boolean weekend, int hour) {
        return switch (rule.getRuleType()) {
            case "WEEKEND_PEAK" -> weekend;
            case "VIP_BARBER" -> {
                BigDecimal threshold = rule.getMinBarberRating() != null
                        ? rule.getMinBarberRating()
                        : BigDecimal.valueOf(4.9);
                yield barber != null
                        && barber.getRating() != null
                        && barber.getRating().compareTo(threshold) >= 0;
            }
            case "OFF_PEAK" -> inHourWindow(hour, rule.getHourStart(), rule.getHourEnd(), 8, 11);
            case "PEAK_HOUR" -> inHourWindow(hour, rule.getHourStart(), rule.getHourEnd(), 17, 20);
            case "PROMO" -> true;
            default -> false;
        };
    }

    private boolean inHourWindow(int hour, Integer start, Integer end, int defaultStart, int defaultEnd) {
        int from = start != null ? start : defaultStart;
        int to = end != null ? end : defaultEnd;
        return hour >= from && hour < to;
    }

    private boolean isRuleInWindow(PricingRule rule, ZonedDateTime bookingTime) {
        if (rule.getStartsAt() != null && bookingTime.isBefore(rule.getStartsAt())) {
            return false;
        }
        if (rule.getEndsAt() != null && bookingTime.isAfter(rule.getEndsAt())) {
            return false;
        }
        return true;
    }

    private BigDecimal resolveAmount(PricingRule rule, BigDecimal base) {
        BigDecimal amount = rule.getAmountEtb() != null ? rule.getAmountEtb() : BigDecimal.ZERO;
        if ("PERCENT".equalsIgnoreCase(rule.getAmountType())) {
            return base.multiply(amount).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
        }
        return amount;
    }

    private boolean isWeekend(ZonedDateTime bookingTime) {
        DayOfWeek day = bookingTime.getDayOfWeek();
        return day == DayOfWeek.SATURDAY || day == DayOfWeek.SUNDAY;
    }
}
