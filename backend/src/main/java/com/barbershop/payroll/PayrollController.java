package com.barbershop.payroll;

import com.barbershop.domain.Branch;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.security.AuthenticatedUser;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/payroll")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class PayrollController {

    private final PayrollService payrollService;
    private final TenantAccessService tenantAccessService;

    @Data
    public static class CreatePayrollRunRequest {
        private UUID branchId;
        @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)
        private LocalDate periodStart;
        @DateTimeFormat(iso = DateTimeFormat.ISO.DATE)
        private LocalDate periodEnd;
    }

    @Data
    public static class AdjustLineRequest {
        private BigDecimal adjustmentEtb;
        private String notes;
    }

    @GetMapping("/runs")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    public ResponseEntity<List<PayrollService.PayrollRunDto>> listRuns(
            @RequestParam UUID branchId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        tenantAccessService.requireBranchAccess(user, branchId);
        return ResponseEntity.ok(payrollService.listRuns(branchId));
    }

    @GetMapping("/runs/{id}")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    public ResponseEntity<PayrollService.PayrollRunDto> getRun(@PathVariable UUID id) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        PayrollRun run = payrollService.requireRun(id);
        tenantAccessService.requireBranchAccess(user, run.getBranch().getId());
        return ResponseEntity.ok(payrollService.getRun(id));
    }

    @PostMapping("/runs")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    public ResponseEntity<PayrollService.PayrollRunDto> createRun(
            @RequestBody CreatePayrollRunRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        if (request.getBranchId() == null) {
            throw new IllegalArgumentException("branchId is required");
        }
        Branch branch = tenantAccessService.requireBranchAccess(user, request.getBranchId());
        return ResponseEntity.ok(payrollService.createRun(
                branch, request.getPeriodStart(), request.getPeriodEnd()));
    }

    @PostMapping("/runs/{id}/recalculate")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    public ResponseEntity<PayrollService.PayrollRunDto> recalculate(@PathVariable UUID id) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        PayrollRun run = payrollService.requireRun(id);
        tenantAccessService.requireBranchAccess(user, run.getBranch().getId());
        return ResponseEntity.ok(payrollService.recalculate(id));
    }

    @PatchMapping("/runs/{id}/lines/{lineId}")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    public ResponseEntity<PayrollService.PayrollRunDto> adjustLine(
            @PathVariable UUID id,
            @PathVariable UUID lineId,
            @RequestBody AdjustLineRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        PayrollRun run = payrollService.requireRun(id);
        tenantAccessService.requireBranchAccess(user, run.getBranch().getId());
        return ResponseEntity.ok(payrollService.adjustLine(
                id, lineId, request.getAdjustmentEtb(), request.getNotes()));
    }

    @PostMapping("/runs/{id}/approve")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    public ResponseEntity<PayrollService.PayrollRunDto> approve(@PathVariable UUID id) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        PayrollRun run = payrollService.requireRun(id);
        tenantAccessService.requireBranchAccess(user, run.getBranch().getId());
        return ResponseEntity.ok(payrollService.approve(id));
    }

    @PostMapping("/runs/{id}/mark-paid")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    public ResponseEntity<PayrollService.PayrollRunDto> markPaid(@PathVariable UUID id) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        PayrollRun run = payrollService.requireRun(id);
        tenantAccessService.requireBranchAccess(user, run.getBranch().getId());
        return ResponseEntity.ok(payrollService.markPaid(id));
    }
}
