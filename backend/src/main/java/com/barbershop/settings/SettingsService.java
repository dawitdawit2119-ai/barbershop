package com.barbershop.settings;

import com.barbershop.domain.Organization;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.domain.Branch;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.OrganizationRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class SettingsService {

    public static final String TAX_RATE = "tax_rate_percent";
    public static final String BOOKING_BUFFER = "booking_buffer_minutes";
    public static final String REVIEW_AUTO_APPROVE = "review_auto_approve";
    public static final String REVIEW_EDIT_WINDOW_HOURS = "review_edit_window_hours";
    public static final String REVIEW_SUBMIT_WINDOW_DAYS = "review_submit_window_days";
    public static final String CANCELLATION_HOURS = "cancellation_notice_hours";
    public static final String LOYALTY_POINTS_PER_ETB = "loyalty_points_per_etb";
    public static final String BOOKING_DEPOSIT_PERCENT = "booking_deposit_percent";
    public static final String DEPOSIT_HOLD_MINUTES = "deposit_hold_minutes";
    public static final String LATE_ARRIVAL_GRACE_MINUTES = "late_arrival_grace_minutes";
    public static final String NO_SHOW_GRACE_MINUTES = "no_show_grace_minutes";
    public static final String QUEUE_NOTIFY_MISS_MINUTES = "queue_notify_miss_minutes";
    public static final String APPOINTMENT_CHAIR_HOLD_MINUTES = "appointment_chair_hold_minutes";
    public static final String MARKETING_ENABLED = "marketing_enabled";
    public static final String MARKETING_REBOOKING_DAYS = "marketing_rebooking_days";
    public static final String PRICING_WEEKEND_SURCHARGE = "pricing_weekend_surcharge_etb";
    public static final String PRICING_VIP_SURCHARGE = "pricing_vip_surcharge_etb";
    public static final String PRICING_OFFPEAK_DISCOUNT = "pricing_offpeak_discount_etb";

    private final OrganizationSettingRepository settingRepository;
    private final OrganizationRepository organizationRepository;
    private final BranchRepository branchRepository;
    private final TenantAccessService tenantAccessService;

    private static final Map<String, String> DEFAULTS = Map.ofEntries(
            Map.entry(TAX_RATE, "15"),
            Map.entry(BOOKING_BUFFER, "5"),
            Map.entry(REVIEW_AUTO_APPROVE, "false"),
            Map.entry(REVIEW_EDIT_WINDOW_HOURS, "24"),
            Map.entry(REVIEW_SUBMIT_WINDOW_DAYS, "30"),
            Map.entry(CANCELLATION_HOURS, "24"),
            Map.entry(LOYALTY_POINTS_PER_ETB, "1"),
            Map.entry(BOOKING_DEPOSIT_PERCENT, "20"),
            Map.entry(DEPOSIT_HOLD_MINUTES, "15"),
            Map.entry(LATE_ARRIVAL_GRACE_MINUTES, "10"),
            Map.entry(NO_SHOW_GRACE_MINUTES, "30"),
            Map.entry(QUEUE_NOTIFY_MISS_MINUTES, "5"),
            Map.entry(APPOINTMENT_CHAIR_HOLD_MINUTES, "15"),
            Map.entry(MARKETING_ENABLED, "true"),
            Map.entry(MARKETING_REBOOKING_DAYS, "21"),
            Map.entry(PRICING_WEEKEND_SURCHARGE, "50"),
            Map.entry(PRICING_VIP_SURCHARGE, "100"),
            Map.entry(PRICING_OFFPEAK_DISCOUNT, "0")
    );

    @Data
    @Builder
    public static class SettingsSnapshot {
        private UUID organizationId;
        private Map<String, String> values;
    }

    @Transactional(readOnly = true)
    public SettingsSnapshot getSettings(AuthenticatedUser authUser) {
        UUID orgId = tenantAccessService.requireOrganizationId(authUser);
        Map<String, String> values = new LinkedHashMap<>(DEFAULTS);
        settingRepository.findByOrganizationId(orgId)
                .forEach(s -> values.put(s.getSettingKey(), s.getSettingValue()));
        return SettingsSnapshot.builder().organizationId(orgId).values(values).build();
    }

    @Transactional(readOnly = true)
    public boolean isReviewAutoApprove(UUID organizationId) {
        return "true".equalsIgnoreCase(getRawSetting(organizationId, REVIEW_AUTO_APPROVE));
    }

    /** Hours after submit during which the customer may edit. 0 = edits disabled. */
    @Transactional(readOnly = true)
    public int getReviewEditWindowHours(UUID organizationId) {
        return parseNonNegativeInt(getRawSetting(organizationId, REVIEW_EDIT_WINDOW_HOURS), 24);
    }

    /** Days after appointment end during which a review may be submitted. 0 = unlimited. */
    @Transactional(readOnly = true)
    public int getReviewSubmitWindowDays(UUID organizationId) {
        return parseNonNegativeInt(getRawSetting(organizationId, REVIEW_SUBMIT_WINDOW_DAYS), 30);
    }

    @Transactional(readOnly = true)
    public BigDecimal getTaxRatePercent(UUID organizationId) {
        String raw = getRawSetting(organizationId, TAX_RATE);
        try {
            return new BigDecimal(raw);
        } catch (Exception ex) {
            return BigDecimal.valueOf(15);
        }
    }

    @Transactional(readOnly = true)
    public int getBookingBufferMinutes(UUID organizationId) {
        String raw = getRawSetting(organizationId, BOOKING_BUFFER);
        try {
            return Math.max(0, Integer.parseInt(raw.trim()));
        } catch (Exception ex) {
            return 5;
        }
    }

    @Transactional(readOnly = true)
    public int getBookingBufferMinutesForBranch(UUID branchId) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));
        if (branch.getOrganization() == null) {
            return 5;
        }
        return getBookingBufferMinutes(branch.getOrganization().getId());
    }

    @Transactional(readOnly = true)
    public int getCancellationNoticeHours(UUID organizationId) {
        String raw = getRawSetting(organizationId, CANCELLATION_HOURS);
        try {
            return Math.max(0, Integer.parseInt(raw.trim()));
        } catch (Exception ex) {
            return 24;
        }
    }

    @Transactional(readOnly = true)
    public BigDecimal getBookingDepositPercent(UUID organizationId) {
        String raw = getRawSetting(organizationId, BOOKING_DEPOSIT_PERCENT);
        try {
            BigDecimal pct = new BigDecimal(raw.trim());
            if (pct.compareTo(BigDecimal.ZERO) < 0) {
                return BigDecimal.ZERO;
            }
            if (pct.compareTo(BigDecimal.valueOf(100)) > 0) {
                return BigDecimal.valueOf(100);
            }
            return pct;
        } catch (Exception ex) {
            return BigDecimal.valueOf(30);
        }
    }

    @Transactional(readOnly = true)
    public int getDepositHoldMinutes(UUID organizationId) {
        return parsePositiveInt(getRawSetting(organizationId, DEPOSIT_HOLD_MINUTES), 15);
    }

    @Transactional(readOnly = true)
    public int getLateArrivalGraceMinutes(UUID organizationId) {
        return parsePositiveInt(getRawSetting(organizationId, LATE_ARRIVAL_GRACE_MINUTES), 10);
    }

    @Transactional(readOnly = true)
    public int getNoShowGraceMinutes(UUID organizationId) {
        return parsePositiveInt(getRawSetting(organizationId, NO_SHOW_GRACE_MINUTES), 30);
    }

    @Transactional(readOnly = true)
    public int getQueueNotifyMissMinutes(UUID organizationId) {
        return parsePositiveInt(getRawSetting(organizationId, QUEUE_NOTIFY_MISS_MINUTES), 5);
    }

    @Transactional(readOnly = true)
    public int getAppointmentChairHoldMinutes(UUID organizationId) {
        return parsePositiveInt(getRawSetting(organizationId, APPOINTMENT_CHAIR_HOLD_MINUTES), 15);
    }

    private int parsePositiveInt(String raw, int fallback) {
        try {
            return Math.max(0, Integer.parseInt(raw.trim()));
        } catch (Exception ex) {
            return fallback;
        }
    }

    private int parseNonNegativeInt(String raw, int fallback) {
        return parsePositiveInt(raw, fallback);
    }

    @Transactional(readOnly = true)
    public BigDecimal getLoyaltyPointsPerEtb(UUID organizationId) {
        String raw = getRawSetting(organizationId, LOYALTY_POINTS_PER_ETB);
        try {
            return new BigDecimal(raw);
        } catch (Exception ex) {
            return BigDecimal.ONE;
        }
    }

    @Transactional(readOnly = true)
    public boolean isMarketingEnabled(UUID organizationId) {
        return !"false".equalsIgnoreCase(getRawSetting(organizationId, MARKETING_ENABLED));
    }

    @Transactional(readOnly = true)
    public int getMarketingRebookingDays(UUID organizationId) {
        try {
            return Math.max(1, Integer.parseInt(getRawSetting(organizationId, MARKETING_REBOOKING_DAYS).trim()));
        } catch (Exception ex) {
            return 21;
        }
    }

    @Transactional(readOnly = true)
    public BigDecimal getPricingWeekendSurcharge(UUID organizationId) {
        return parseMoney(getRawSetting(organizationId, PRICING_WEEKEND_SURCHARGE), BigDecimal.valueOf(50));
    }

    @Transactional(readOnly = true)
    public BigDecimal getPricingVipSurcharge(UUID organizationId) {
        return parseMoney(getRawSetting(organizationId, PRICING_VIP_SURCHARGE), BigDecimal.valueOf(100));
    }

    @Transactional(readOnly = true)
    public BigDecimal getPricingOffpeakDiscount(UUID organizationId) {
        return parseMoney(getRawSetting(organizationId, PRICING_OFFPEAK_DISCOUNT), BigDecimal.ZERO);
    }

    private BigDecimal parseMoney(String raw, BigDecimal fallback) {
        try {
            return new BigDecimal(raw.trim()).max(BigDecimal.ZERO);
        } catch (Exception ex) {
            return fallback;
        }
    }

    @Transactional(readOnly = true)
    public UUID getOrganizationIdForBranch(UUID branchId) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));
        if (branch.getOrganization() == null) {
            throw new IllegalStateException("Branch has no organization");
        }
        return branch.getOrganization().getId();
    }

    @Transactional
    public SettingsSnapshot updateSettings(AuthenticatedUser authUser, Map<String, String> updates) {
        UUID orgId = tenantAccessService.requireOrganizationId(authUser);
        Organization org = organizationRepository.findById(orgId)
                .orElseThrow(() -> new IllegalArgumentException("Organization not found"));

        for (Map.Entry<String, String> entry : updates.entrySet()) {
            if (!DEFAULTS.containsKey(entry.getKey())) {
                throw new IllegalArgumentException("Unknown setting: " + entry.getKey());
            }
            OrganizationSetting setting = settingRepository
                    .findByOrganizationIdAndSettingKey(orgId, entry.getKey())
                    .orElseGet(() -> OrganizationSetting.builder()
                            .organization(org)
                            .settingKey(entry.getKey())
                            .build());
            setting.setSettingValue(entry.getValue());
            settingRepository.save(setting);
        }

        return getSettings(authUser);
    }

    private String getRawSetting(UUID organizationId, String key) {
        return settingRepository.findByOrganizationIdAndSettingKey(organizationId, key)
                .map(OrganizationSetting::getSettingValue)
                .orElse(DEFAULTS.get(key));
    }
}
