package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.PosOrder;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.PosOrderRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class StaffEconomicsService {

    private final BarberRepository barberRepository;
    private final PosOrderRepository posOrderRepository;

    @Data
    @Builder
    public static class StaffPayoutReport {
        private UUID barberId;
        private String barberName;
        private String compensationType;
        private BigDecimal totalRevenueGenerated;
        private BigDecimal commissionEtb;
        private BigDecimal salaryEtb;
        private BigDecimal chairRentEtb;
        private BigDecimal calculatedPayout;
        private BigDecimal shopNetShare;
    }

    public StaffPayoutReport calculatePayout(UUID barberId, ZonedDateTime start, ZonedDateTime end) {
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));

        List<PosOrder> orders = posOrderRepository.findByBranchIdAndCreatedAtBetween(
                barber.getBranch().getId(), start, end);

        BigDecimal barberRevenue = orders.stream()
                .filter(o -> o.getBarber() != null && o.getBarber().getId().equals(barberId))
                .map(PosOrder::getTotalEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        String type = barber.getCompensationType() != null ? barber.getCompensationType() : "COMMISSION";
        BigDecimal commission = BigDecimal.ZERO;
        BigDecimal salary = BigDecimal.ZERO;
        BigDecimal chairRent = BigDecimal.ZERO;
        BigDecimal payout = BigDecimal.ZERO;
        BigDecimal shopShare = BigDecimal.ZERO;

        BigDecimal ratePct = barber.getCommissionRate() != null ? barber.getCommissionRate() : BigDecimal.ZERO;
        BigDecimal monthly = barber.getMonthlySalary() != null ? barber.getMonthlySalary() : BigDecimal.ZERO;
        BigDecimal weeklyRent = barber.getChairRentWeekly() != null ? barber.getChairRentWeekly() : BigDecimal.ZERO;

        switch (type) {
            case "COMMISSION" -> {
                commission = barberRevenue.multiply(ratePct)
                        .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                payout = commission;
                shopShare = barberRevenue.subtract(payout);
            }
            case "FIXED_SALARY" -> {
                salary = monthly.setScale(2, RoundingMode.HALF_UP);
                payout = salary;
                shopShare = barberRevenue.subtract(payout);
            }
            case "CHAIR_RENTAL" -> {
                chairRent = weeklyRent.multiply(BigDecimal.valueOf(4)).setScale(2, RoundingMode.HALF_UP);
                payout = barberRevenue.setScale(2, RoundingMode.HALF_UP);
                shopShare = chairRent;
            }
            case "HYBRID" -> {
                salary = monthly.setScale(2, RoundingMode.HALF_UP);
                commission = barberRevenue.multiply(ratePct)
                        .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                payout = salary.add(commission);
                shopShare = barberRevenue.subtract(payout);
            }
            default -> {
                commission = barberRevenue.multiply(ratePct)
                        .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
                payout = commission;
                shopShare = barberRevenue.subtract(payout);
            }
        }

        return StaffPayoutReport.builder()
                .barberId(barberId)
                .barberName(barber.getFullName())
                .compensationType(type)
                .totalRevenueGenerated(barberRevenue.setScale(2, RoundingMode.HALF_UP))
                .commissionEtb(commission.setScale(2, RoundingMode.HALF_UP))
                .salaryEtb(salary.setScale(2, RoundingMode.HALF_UP))
                .chairRentEtb(chairRent.setScale(2, RoundingMode.HALF_UP))
                .calculatedPayout(payout.setScale(2, RoundingMode.HALF_UP))
                .shopNetShare(shopShare.setScale(2, RoundingMode.HALF_UP))
                .build();
    }
}
