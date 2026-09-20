package com.barbershop.analytics;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/analytics/demand")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class DemandForecastController {

    private final DemandForecastService demandForecastService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping
    public ResponseEntity<DemandForecastService.DemandForecast> forecast(
            @RequestParam(defaultValue = "28") int lookbackDays) {
        AuthenticatedUser user = requireDemandView();
        return ResponseEntity.ok(demandForecastService.forecast(user, lookbackDays));
    }

    @GetMapping("/branches/{branchId}/hourly")
    public ResponseEntity<Map<Integer, Long>> branchHourly(
            @PathVariable UUID branchId,
            @RequestParam(defaultValue = "28") int lookbackDays) {
        AuthenticatedUser user = requireDemandView();
        return ResponseEntity.ok(demandForecastService.branchHourlyFill(user, branchId, lookbackDays));
    }

    private AuthenticatedUser requireDemandView() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "demand.view");
        return user;
    }
}
