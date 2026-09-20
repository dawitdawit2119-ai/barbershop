package com.barbershop.accounting;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/finance")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class ExpenseController {

    private final ExpenseService expenseService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping("/expenses")
    public ResponseEntity<List<ExpenseService.ExpenseDto>> list(
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate start,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate end) {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(expenseService.list(user, start, end));
    }

    @PostMapping("/expenses")
    public ResponseEntity<ExpenseService.ExpenseDto> create(@RequestBody ExpenseService.ExpenseRequest request) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.status(HttpStatus.CREATED).body(expenseService.create(user, request));
    }

    @DeleteMapping("/expenses/{id}")
    public ResponseEntity<Void> delete(@PathVariable UUID id) {
        AuthenticatedUser user = requireManage();
        expenseService.delete(user, id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/tax-filings")
    public ResponseEntity<List<ExpenseService.TaxFilingDto>> listFilings() {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(expenseService.listFilings(user));
    }

    @PostMapping("/tax-filings/prepare")
    public ResponseEntity<ExpenseService.TaxFilingDto> prepare(
            @RequestBody Map<String, String> body) {
        AuthenticatedUser user = requireManage();
        LocalDate start = LocalDate.parse(body.get("periodStart"));
        LocalDate end = LocalDate.parse(body.get("periodEnd"));
        return ResponseEntity.status(HttpStatus.CREATED).body(expenseService.prepareFiling(user, start, end));
    }

    @PostMapping("/tax-filings/{id}/file")
    public ResponseEntity<ExpenseService.TaxFilingDto> markFiled(@PathVariable UUID id) {
        // Internal status only — does not call a tax authority (see FinanceModuleScope).
        AuthenticatedUser user = requireManage();
        return ResponseEntity.ok(expenseService.markFiled(user, id));
    }

    private AuthenticatedUser requireView() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        if (!erpPermissionService.hasPermission(user, "expenses.view")
                && !erpPermissionService.hasPermission(user, "finance.view")) {
            throw new org.springframework.security.access.AccessDeniedException("Missing permission: expenses.view");
        }
        return user;
    }

    private AuthenticatedUser requireManage() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        if (!erpPermissionService.hasPermission(user, "expenses.manage")
                && !erpPermissionService.hasPermission(user, "finance.view")) {
            // Owners/admins with finance.view can manage OpEx until fine-grained roles are assigned
            erpPermissionService.requirePermission(user, "expenses.manage");
        }
        return user;
    }
}
