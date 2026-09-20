package com.barbershop.analytics;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.service.SaasSubscriptionService;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.UUID;

@RestController
@RequestMapping("/finance")
@RequiredArgsConstructor
public class FinancialReportController {

    private final FinancialReportService financialReportService;
    private final ErpPermissionService erpPermissionService;
    private final SaasSubscriptionService saasSubscriptionService;

    /** Product boundary: what shop finance covers (and what it deliberately does not). */
    @GetMapping("/scope")
    public ResponseEntity<FinanceModuleScope.ScopeResponse> scope() {
        SecurityUtils.requireAuthenticated();
        return ResponseEntity.ok(FinanceModuleScope.snapshot());
    }

    @GetMapping("/summary")
    public ResponseEntity<FinancialReportService.OrganizationFinancialSummary> organizationSummary(
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate start,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate end) {
        AuthenticatedUser user = requireFinanceAccess();
        return ResponseEntity.ok(financialReportService.getOrganizationSummary(
                user, toStart(start), toEnd(end)));
    }

    @GetMapping("/branches/{branchId}/pnl")
    public ResponseEntity<FinancialReportService.BranchPnLReport> branchPnL(
            @PathVariable UUID branchId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate start,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate end) {
        AuthenticatedUser user = requireFinanceAccess();
        return ResponseEntity.ok(financialReportService.getBranchPnL(
                user, branchId, toStart(start), toEnd(end)));
    }

    private AuthenticatedUser requireFinanceAccess() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "finance.view");
        if (user.getOrganizationId() != null) {
            saasSubscriptionService.assertFeature(user.getOrganizationId(), "analytics");
        }
        return user;
    }

    private ZonedDateTime toStart(LocalDate date) {
        return date.atStartOfDay(ZoneId.systemDefault());
    }

    private ZonedDateTime toEnd(LocalDate date) {
        return date.plusDays(1).atStartOfDay(ZoneId.systemDefault());
    }
}
