package com.barbershop.ai.tools;

import com.barbershop.ai.AiTool;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolResult;
import com.barbershop.analytics.FinancialReportService;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.service.LiveShopService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class RevenueTool implements AiTool {

    private final LiveShopService liveShopService;
    private final FinancialReportService financialReportService;
    private final TenantAccessService tenantAccessService;

    @Override
    public String name() {
        return "revenue";
    }

    @Override
    public String description() {
        return "Today's branch revenue and organization net revenue / estimated profit.";
    }

    @Override
    public Set<String> allowedRoles() {
        return Set.of("OWNER", "ADMIN");
    }

    @Override
    public AiToolResult execute(AiToolContext context) {
        if (context.getBranchId() == null) {
            return AiToolResult.failure(name(), "branchId is required");
        }
        tenantAccessService.requireBranchAccess(context.getUser(), context.getBranchId());

        var live = liveShopService.getLiveShopStatus(context.getBranchId());
        ZonedDateTime start = ZonedDateTime.now(ZoneId.systemDefault()).toLocalDate()
                .atStartOfDay(ZoneId.systemDefault());
        var org = financialReportService.getOrganizationSummary(context.getUser(), start, start.plusDays(1));

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("branchRevenueEtb", live.getTodayRevenueEtb());
        data.put("completedToday", live.getCompletedToday());
        data.put("orgNetRevenueEtb", org.getNetRevenueEtb());
        data.put("orgEstimatedProfitEtb", org.getEstimatedProfitEtb());
        data.put("branchCount", org.getBranches() != null ? org.getBranches().size() : 0);

        String summary = String.format(
                "Today's branch revenue: %s ETB (%d completed). Org net revenue: %s ETB; estimated profit: %s ETB.",
                live.getTodayRevenueEtb(),
                live.getCompletedToday() != null ? live.getCompletedToday() : 0,
                org.getNetRevenueEtb(),
                org.getEstimatedProfitEtb());

        return AiToolResult.success(name(), summary, data);
    }
}
