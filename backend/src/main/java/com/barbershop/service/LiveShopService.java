package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.WalkinQueue;
import com.barbershop.operations.ChairService;
import com.barbershop.repository.BarberRepository;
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
public class LiveShopService {

    private final BranchRepository branchRepository;
    private final BarberRepository barberRepository;
    private final WalkinQueueRepository queueRepository;
    private final PosOrderRepository posOrderRepository;
    private final RedisLiveShopCache redisLiveShopCache;
    private final ChairService chairService;

    @Data
    @Builder
    public static class LiveShopStatus {
        private String branchName;
        private Integer totalChairs;
        private Integer activeChairs;
        private Double utilizationPercent;
        private List<BarberStatus> barbers;
        private List<ChairService.ChairDto> chairs;
        private List<WalkinQueue> queue;
        private BigDecimal todayRevenueEtb;
        private Integer completedToday;
    }

    @Data
    @Builder
    public static class BarberStatus {
        private UUID barberId;
        private String name;
        private String currentStatus;
        private String currentCustomerName;
    }

    public LiveShopStatus getLiveShopStatus(UUID branchId) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));

        List<Barber> barbers = barberRepository.findByBranchId(branchId);
        List<WalkinQueue> activeQueue = queueRepository
                .findByBranchIdAndStatusInOrderByPriorityDescQueueNumberAsc(
                        branchId, List.of("WAITING", "NOTIFIED", "IN_CHAIR"));

        List<BarberStatus> barberStatuses = barbers.stream().map(b -> {
            WalkinQueue inChair = activeQueue.stream()
                    .filter(q -> q.getBarber() != null && q.getBarber().getId().equals(b.getId()) && "IN_CHAIR".equals(q.getStatus()))
                    .findFirst().orElse(null);

            return BarberStatus.builder()
                    .barberId(b.getId())
                    .name(b.getFullName())
                    .currentStatus(inChair != null ? "CUTTING" : (b.getIsAvailable() ? "AVAILABLE" : "OFF"))
                    .currentCustomerName(inChair != null ? inChair.getCustomerName() : null)
                    .build();
        }).toList();

        ChairService.UtilizationReport util = chairService.utilizationInternal(branchId);
        List<ChairService.ChairDto> chairs = util.getChairs();
        int occupied = util.getOccupiedChairs();
        double utilization = util.getUtilizationPercent();
        int totalChairs = util.getTotalChairs() > 0
                ? util.getTotalChairs()
                : (branch.getChairsCount() != null ? branch.getChairsCount() : barbers.size());

        ZonedDateTime startOfDay = LocalDate.now().atStartOfDay(ZoneId.systemDefault());
        ZonedDateTime endOfDay = startOfDay.plusDays(1);

        var todayOrders = posOrderRepository.findByBranchIdAndCreatedAtBetween(branchId, startOfDay, endOfDay);
        BigDecimal todayRevenue = todayOrders.stream()
                .map(o -> o.getTotalEtb())
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        redisLiveShopCache.setQueueCount(branchId, activeQueue.size());

        return LiveShopStatus.builder()
                .branchName(branch.getName())
                .totalChairs(totalChairs)
                .activeChairs(occupied)
                .utilizationPercent(utilization)
                .barbers(barberStatuses)
                .chairs(chairs)
                .queue(activeQueue)
                .todayRevenueEtb(todayRevenue)
                .completedToday(todayOrders.size())
                .build();
    }
}
