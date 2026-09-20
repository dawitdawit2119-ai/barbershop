package com.barbershop.ai.tools;

import com.barbershop.ai.AiTool;
import com.barbershop.ai.AiToolContext;
import com.barbershop.ai.AiToolResult;
import com.barbershop.analytics.DemandForecastService;
import com.barbershop.organization.TenantAccessService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class DemandTool implements AiTool {

    private final DemandForecastService demandForecastService;
    private final TenantAccessService tenantAccessService;

    @Override
    public String name() {
        return "demand";
    }

    @Override
    public String description() {
        return "Demand peaks and quiet windows from recent booking history.";
    }

    @Override
    public Set<String> allowedRoles() {
        return Set.of("OWNER", "ADMIN", "BRANCH_MANAGER");
    }

    @Override
    public AiToolResult execute(AiToolContext context) {
        tenantAccessService.requireOrganizationId(context.getUser());

        int lookback = 28;
        if (context.getParams() != null && context.getParams().get("lookbackDays") instanceof Number n) {
            lookback = n.intValue();
        }

        var forecast = demandForecastService.forecast(context.getUser(), lookback);
        var peaks = forecast.getPeakWindows() != null ? forecast.getPeakWindows() : java.util.List.<DemandForecastService.PeakWindow>of();
        var quiet = forecast.getQuietWindows() != null ? forecast.getQuietWindows() : java.util.List.<DemandForecastService.PeakWindow>of();

        Map<String, Object> data = new LinkedHashMap<>();
        data.put("totalBookings", forecast.getTotalBookings());
        data.put("lookbackDays", lookback);
        data.put("peakWindows", peaks.stream().limit(3).map(p -> Map.of(
                "day", p.getDayLabel(),
                "hour", p.getHour(),
                "bookings", p.getBookings(),
                "recommendation", p.getRecommendation() != null ? p.getRecommendation() : ""
        )).toList());
        data.put("quietWindows", quiet.stream().limit(3).map(p -> Map.of(
                "day", p.getDayLabel(),
                "hour", p.getHour(),
                "bookings", p.getBookings()
        )).toList());

        String peakText = peaks.isEmpty()
                ? "no clear peaks"
                : peaks.get(0).getDayLabel() + " " + peaks.get(0).getHour() + ":00 ("
                + peaks.get(0).getBookings() + " bookings)";
        String summary = String.format(
                "Demand over last %d days (%d bookings). Busiest: %s.",
                lookback, forecast.getTotalBookings(), peakText);

        return AiToolResult.success(name(), summary, data);
    }
}
