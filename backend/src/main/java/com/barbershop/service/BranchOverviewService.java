package com.barbershop.service;

import com.barbershop.domain.Branch;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.PosOrderRepository;
import com.barbershop.repository.WalkinQueueRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class BranchOverviewService {

    private final BranchRepository branchRepository;
    private final PosOrderRepository posOrderRepository;
    private final AppointmentRepository appointmentRepository;
    private final WalkinQueueRepository walkinQueueRepository;

    @Data
    @Builder
    public static class BranchOverview {
        private UUID id;
        private String name;
        private String area;
        private int chairsCount;
        private BigDecimal todayRevenueEtb;
        private int appointmentsToday;
        private int completedToday;
        private int queueSize;
    }

    @Data
    @Builder
    public static class OrganizationOverview {
        private BigDecimal totalRevenueEtb;
        private int totalBookings;
        private List<BranchOverview> branches;
    }

    public OrganizationOverview getOrganizationOverview() {
        return getOrganizationOverview(null);
    }

    public OrganizationOverview getOrganizationOverview(UUID organizationId) {
        ZonedDateTime startOfDay = LocalDate.now().atStartOfDay(ZoneId.systemDefault());
        ZonedDateTime endOfDay = startOfDay.plusDays(1);

        if (organizationId == null) {
            return OrganizationOverview.builder()
                    .totalRevenueEtb(BigDecimal.ZERO)
                    .totalBookings(0)
                    .branches(List.of())
                    .build();
        }

        List<Branch> activeBranches = branchRepository.findByOrganizationIdAndIsActiveTrue(organizationId);

        List<BranchOverview> branches = activeBranches.stream()
                .map(branch -> toBranchOverview(branch, startOfDay, endOfDay))
                .toList();

        BigDecimal totalRevenue = branches.stream()
                .map(BranchOverview::getTodayRevenueEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        int totalBookings = branches.stream()
                .mapToInt(BranchOverview::getAppointmentsToday)
                .sum();

        return OrganizationOverview.builder()
                .totalRevenueEtb(totalRevenue)
                .totalBookings(totalBookings)
                .branches(branches)
                .build();
    }

    private BranchOverview toBranchOverview(Branch branch, ZonedDateTime startOfDay, ZonedDateTime endOfDay) {
        UUID branchId = branch.getId();

        var todayOrders = posOrderRepository.findByBranchIdAndCreatedAtBetween(branchId, startOfDay, endOfDay);
        BigDecimal todayRevenue = todayOrders.stream()
                .map(o -> o.getTotalEtb())
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        int appointmentsToday = appointmentRepository
                .findByBranchIdAndStartTimeBetween(branchId, startOfDay, endOfDay)
                .size();

        int queueSize = walkinQueueRepository
                .findByBranchIdAndStatusInOrderByQueueNumberAsc(branchId, List.of("WAITING", "NOTIFIED", "IN_CHAIR"))
                .size();

        return BranchOverview.builder()
                .id(branchId)
                .name(branch.getName())
                .area(branch.getArea())
                .chairsCount(branch.getChairsCount())
                .todayRevenueEtb(todayRevenue)
                .appointmentsToday(appointmentsToday)
                .completedToday(todayOrders.size())
                .queueSize(queueSize)
                .build();
    }
}
