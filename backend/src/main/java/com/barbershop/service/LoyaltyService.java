package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Customer;
import com.barbershop.domain.LoyaltyAccount;
import com.barbershop.domain.LoyaltyLedgerEntry;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.LoyaltyAccountRepository;
import com.barbershop.repository.LoyaltyLedgerRepository;
import com.barbershop.settings.SettingsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class LoyaltyService {

    private static final int VIP_THRESHOLD = 2000;
    private static final int GOLD_THRESHOLD = 1000;
    private static final int SILVER_THRESHOLD = 500;

    private final LoyaltyAccountRepository loyaltyAccountRepository;
    private final CustomerRepository customerRepository;
    private final BarberRepository barberRepository;
    private final SettingsService settingsService;
    private final LoyaltyLedgerRepository loyaltyLedgerRepository;

    @Data
    @Builder
    public static class LoyaltySummary {
        private UUID id;
        private UUID customerId;
        private UUID barberId;
        private String barberName;
        private int pointsBalance;
        private int pointsEarned;
        private String vipTier;
        private int pointsToNextTier;
        private String nextRewardHint;
    }

    @Transactional(readOnly = true)
    public List<LoyaltySummary> getCustomerLoyalty(UUID customerId) {
        return loyaltyAccountRepository.findByCustomerIdOrderByPointsBalanceDesc(customerId).stream()
                .map(this::toSummary)
                .toList();
    }

    private static final int POINTS_PER_50_ETB = 100;

    @Data
    @Builder
    public static class RedemptionResult {
        private boolean applied;
        private int pointsRedeemed;
        private BigDecimal discountEtb;
        private int remainingBalance;
    }

    @Transactional
    public RedemptionResult redeemPoints(UUID customerId, UUID barberId, int pointsToRedeem) {
        return redeemPoints(customerId, barberId, pointsToRedeem, null);
    }

    /**
     * Redeem loyalty points. When {@code appointmentId} is set, the ledger unique key
     * makes this idempotent for service completion retries.
     */
    @Transactional
    public RedemptionResult redeemPoints(UUID customerId, UUID barberId, int pointsToRedeem, UUID appointmentId) {
        if (pointsToRedeem <= 0) {
            return RedemptionResult.builder().applied(false).build();
        }

        if (appointmentId != null
                && loyaltyLedgerRepository.existsByAppointmentIdAndEntryType(appointmentId, "REDEEM")) {
            LoyaltyLedgerEntry existing = loyaltyLedgerRepository
                    .findByAppointmentIdAndEntryType(appointmentId, "REDEEM").orElseThrow();
            LoyaltyAccount account = loyaltyAccountRepository.findByCustomerIdAndBarberId(customerId, barberId)
                    .orElse(null);
            return RedemptionResult.builder()
                    .applied(true)
                    .pointsRedeemed(existing.getPoints())
                    .discountEtb(existing.getAmountEtb() != null ? existing.getAmountEtb() : BigDecimal.ZERO)
                    .remainingBalance(account != null ? account.getPointsBalance() : 0)
                    .build();
        }

        LoyaltyAccount account = loyaltyAccountRepository.findByCustomerIdAndBarberId(customerId, barberId)
                .orElseThrow(() -> new IllegalStateException("No loyalty account for this barber"));

        if (account.getPointsBalance() < pointsToRedeem) {
            throw new IllegalStateException("Insufficient loyalty points");
        }

        int discountUnits = pointsToRedeem / POINTS_PER_50_ETB;
        if (discountUnits <= 0) {
            throw new IllegalStateException("Minimum redemption is " + POINTS_PER_50_ETB + " points");
        }

        int actualPoints = discountUnits * POINTS_PER_50_ETB;
        BigDecimal discountEtb = BigDecimal.valueOf(discountUnits * 50L);

        if (appointmentId != null) {
            try {
                loyaltyLedgerRepository.saveAndFlush(LoyaltyLedgerEntry.builder()
                        .appointmentId(appointmentId)
                        .customerId(customerId)
                        .barberId(barberId)
                        .entryType("REDEEM")
                        .points(actualPoints)
                        .amountEtb(discountEtb)
                        .build());
            } catch (org.springframework.dao.DataIntegrityViolationException ex) {
                return redeemPoints(customerId, barberId, pointsToRedeem, appointmentId);
            }
        }

        account.setPointsBalance(account.getPointsBalance() - actualPoints);
        account.setVipTier(calculateTier(account.getPointsBalance()));
        loyaltyAccountRepository.save(account);

        return RedemptionResult.builder()
                .applied(true)
                .pointsRedeemed(actualPoints)
                .discountEtb(discountEtb)
                .remainingBalance(account.getPointsBalance())
                .build();
    }

    @Transactional
    public LoyaltySummary accruePoints(UUID customerId, UUID barberId, BigDecimal amountSpentEtb) {
        return accruePoints(customerId, barberId, amountSpentEtb, null);
    }

    @Transactional
    public LoyaltySummary accruePoints(UUID customerId, UUID barberId, BigDecimal amountSpentEtb, UUID appointmentId) {
        if (appointmentId != null
                && loyaltyLedgerRepository.existsByAppointmentIdAndEntryType(appointmentId, "ACCRUE")) {
            LoyaltyLedgerEntry existing = loyaltyLedgerRepository
                    .findByAppointmentIdAndEntryType(appointmentId, "ACCRUE").orElseThrow();
            LoyaltySummary summary = getOrCreateAccount(customerId, barberId);
            summary.setPointsEarned(existing.getPoints());
            return summary;
        }

        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        java.math.BigDecimal pointsPerEtb = java.math.BigDecimal.ONE;
        if (barber.getBranch() != null && barber.getBranch().getOrganization() != null) {
            pointsPerEtb = settingsService.getLoyaltyPointsPerEtb(barber.getBranch().getOrganization().getId());
        }
        int pointsEarned = amountSpentEtb.multiply(pointsPerEtb).intValue();
        if (pointsEarned <= 0) {
            return getOrCreateAccount(customerId, barberId);
        }

        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));

        if (appointmentId != null) {
            try {
                loyaltyLedgerRepository.saveAndFlush(LoyaltyLedgerEntry.builder()
                        .appointmentId(appointmentId)
                        .customerId(customerId)
                        .barberId(barberId)
                        .entryType("ACCRUE")
                        .points(pointsEarned)
                        .amountEtb(amountSpentEtb)
                        .build());
            } catch (org.springframework.dao.DataIntegrityViolationException ex) {
                return accruePoints(customerId, barberId, amountSpentEtb, appointmentId);
            }
        }

        LoyaltyAccount account = loyaltyAccountRepository.findByCustomerIdAndBarberId(customerId, barberId)
                .orElseGet(() -> LoyaltyAccount.builder()
                        .customer(customer)
                        .barber(barber)
                        .pointsBalance(0)
                        .vipTier("STANDARD")
                        .build());

        account.setPointsBalance(account.getPointsBalance() + pointsEarned);
        account.setVipTier(calculateTier(account.getPointsBalance()));

        LoyaltyAccount saved = loyaltyAccountRepository.save(account);
        LoyaltySummary summary = toSummary(saved);
        summary.setPointsEarned(pointsEarned);
        return summary;
    }

    /** Marketing bonus points (loyalty reward action). */
    @Transactional
    public LoyaltySummary grantBonusPoints(UUID customerId, UUID barberId, int points, String reason) {
        if (points <= 0) {
            return getOrCreateAccount(customerId, barberId);
        }
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));

        LoyaltyAccount account = loyaltyAccountRepository.findByCustomerIdAndBarberId(customerId, barberId)
                .orElseGet(() -> LoyaltyAccount.builder()
                        .customer(customer)
                        .barber(barber)
                        .pointsBalance(0)
                        .vipTier("STANDARD")
                        .build());

        account.setPointsBalance(account.getPointsBalance() + points);
        account.setVipTier(calculateTier(account.getPointsBalance()));
        LoyaltyAccount saved = loyaltyAccountRepository.save(account);

        loyaltyLedgerRepository.save(LoyaltyLedgerEntry.builder()
                .customerId(customerId)
                .barberId(barberId)
                .entryType("BONUS")
                .points(points)
                .amountEtb(BigDecimal.ZERO)
                .build());

        LoyaltySummary summary = toSummary(saved);
        summary.setPointsEarned(points);
        return summary;
    }

    private LoyaltySummary getOrCreateAccount(UUID customerId, UUID barberId) {
        return loyaltyAccountRepository.findByCustomerIdAndBarberId(customerId, barberId)
                .map(this::toSummary)
                .orElse(LoyaltySummary.builder()
                        .customerId(customerId)
                        .barberId(barberId)
                        .pointsBalance(0)
                        .vipTier("STANDARD")
                        .pointsToNextTier(SILVER_THRESHOLD)
                        .nextRewardHint("500 pts → Free Beard Trim")
                        .build());
    }

    private LoyaltySummary toSummary(LoyaltyAccount account) {
        int balance = account.getPointsBalance();
        int nextThreshold = nextTierThreshold(balance);
        int pointsToNext = Math.max(0, nextThreshold - balance);

        return LoyaltySummary.builder()
                .id(account.getId())
                .customerId(account.getCustomer().getId())
                .barberId(account.getBarber().getId())
                .barberName(account.getBarber().getFullName())
                .pointsBalance(balance)
                .vipTier(account.getVipTier())
                .pointsToNextTier(pointsToNext)
                .nextRewardHint(rewardHint(balance))
                .build();
    }

    private String calculateTier(int points) {
        if (points >= VIP_THRESHOLD) return "VIP";
        if (points >= GOLD_THRESHOLD) return "GOLD";
        if (points >= SILVER_THRESHOLD) return "SILVER";
        return "STANDARD";
    }

    private int nextTierThreshold(int points) {
        if (points < SILVER_THRESHOLD) return SILVER_THRESHOLD;
        if (points < GOLD_THRESHOLD) return GOLD_THRESHOLD;
        if (points < VIP_THRESHOLD) return VIP_THRESHOLD;
        return VIP_THRESHOLD;
    }

    private String rewardHint(int points) {
        if (points < 500) return "500 pts → Free Beard Trim";
        if (points < 1000) return "1000 pts → Free Haircut";
        if (points < 2000) return "2000 pts → Premium Package";
        return "VIP tier unlocked!";
    }
}
