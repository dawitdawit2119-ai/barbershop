package com.barbershop.ai.tools;

import com.barbershop.ai.AiTool;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolResult;
import com.barbershop.domain.Barber;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BarberRepository;
import com.barbershop.service.LiveShopService;
import com.barbershop.service.StaffEconomicsService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class BarberPerformanceTool implements AiTool {

    private final BarberRepository barberRepository;
    private final StaffEconomicsService staffEconomicsService;
    private final LiveShopService liveShopService;
    private final TenantAccessService tenantAccessService;

    @Override
    public String name() {
        return "barberPerformance";
    }

    @Override
    public String description() {
        return "Barber ratings and today's revenue generated per barber at the branch.";
    }

    @Override
    public Set<String> allowedRoles() {
        return Set.of("OWNER", "ADMIN", "BRANCH_MANAGER");
    }

    @Override
    public AiToolResult execute(AiToolContext context) {
        if (context.getBranchId() == null) {
            return AiToolResult.failure(name(), "branchId is required");
        }
        tenantAccessService.requireBranchAccess(context.getUser(), context.getBranchId());

        ZonedDateTime start = LocalDate.now().atStartOfDay(ZoneId.systemDefault());
        ZonedDateTime end = start.plusDays(1);
        List<Barber> barbers = barberRepository.findByBranchId(context.getBranchId());
        var live = liveShopService.getLiveShopStatus(context.getBranchId());

        List<Map<String, Object>> rows = new ArrayList<>();
        for (Barber barber : barbers) {
            var payout = staffEconomicsService.calculatePayout(barber.getId(), start, end);
            String status = live.getBarbers() == null ? "—"
                    : live.getBarbers().stream()
                    .filter(b -> barber.getId().equals(b.getBarberId()))
                    .map(LiveShopService.BarberStatus::getCurrentStatus)
                    .findFirst()
                    .orElse("OFF");

            Map<String, Object> row = new LinkedHashMap<>();
            row.put("barberId", barber.getId());
            row.put("name", barber.getFullName());
            row.put("rating", barber.getRating());
            row.put("totalReviews", barber.getTotalReviews());
            row.put("todayRevenueEtb", payout.getTotalRevenueGenerated());
            row.put("status", status);
            rows.add(row);
        }

        rows.sort(Comparator.comparing(
                (Map<String, Object> r) -> (BigDecimal) r.get("todayRevenueEtb"),
                Comparator.nullsLast(Comparator.reverseOrder())));

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("barbers", rows);

        String top = rows.isEmpty() ? "No barbers"
                : rows.get(0).get("name") + " (" + rows.get(0).get("todayRevenueEtb") + " ETB today)";
        String summary = String.format("%d barbers. Top today: %s.", rows.size(), top);

        return AiToolResult.success(name(), summary, data);
    }
}
