package com.barbershop.ai.tools;

import com.barbershop.ai.AiTool;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolResult;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.service.LiveShopService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class QueueTool implements AiTool {

    private final LiveShopService liveShopService;
    private final TenantAccessService tenantAccessService;

    @Override
    public String name() {
        return "queue";
    }

    @Override
    public String description() {
        return "Live walk-in queue size, chairs cutting, and utilization for a branch.";
    }

    @Override
    public Set<String> allowedRoles() {
        return Set.of("OWNER", "ADMIN", "BRANCH_MANAGER", "RECEPTIONIST", "BARBER", "CASHIER");
    }

    @Override
    public AiToolResult execute(AiToolContext context) {
        if (context.getBranchId() == null) {
            return AiToolResult.failure(name(), "branchId is required");
        }
        tenantAccessService.requireBranchAccess(context.getUser(), context.getBranchId());

        var live = liveShopService.getLiveShopStatus(context.getBranchId());
        int queueSize = live.getQueue() != null ? live.getQueue().size() : 0;
        int cutting = live.getBarbers() != null
                ? (int) live.getBarbers().stream().filter(b -> "CUTTING".equals(b.getCurrentStatus())).count()
                : 0;
        int available = live.getBarbers() != null
                ? (int) live.getBarbers().stream().filter(b -> "AVAILABLE".equals(b.getCurrentStatus())).count()
                : 0;

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("queueSize", queueSize);
        data.put("cutting", cutting);
        data.put("available", available);
        data.put("utilizationPercent", live.getUtilizationPercent());
        data.put("activeChairs", live.getActiveChairs());
        data.put("totalChairs", live.getTotalChairs());

        String summary = String.format(
                "Queue: %d waiting. Chairs cutting: %d, available: %d. Utilization: %.0f%%.",
                queueSize, cutting, available,
                live.getUtilizationPercent() != null ? live.getUtilizationPercent() : 0.0);

        return AiToolResult.success(name(), summary, data);
    }
}
