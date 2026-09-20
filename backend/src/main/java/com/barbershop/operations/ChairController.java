package com.barbershop.operations;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/operations")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class ChairController {

    private final ChairService chairService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping("/branches/{branchId}/chairs")
    public ResponseEntity<List<ChairService.ChairDto>> listChairs(@PathVariable UUID branchId) {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(chairService.listChairs(user, branchId));
    }

    @GetMapping("/branches/{branchId}/utilization")
    public ResponseEntity<ChairService.UtilizationReport> utilization(@PathVariable UUID branchId) {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(chairService.utilization(user, branchId));
    }

    @PostMapping("/chairs/{chairId}/assign")
    public ResponseEntity<ChairService.ChairDto> assign(
            @PathVariable UUID chairId,
            @RequestBody ChairService.AssignRequest request) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.ok(chairService.assign(user, chairId, request));
    }

    @PostMapping("/chairs/{chairId}/unassign")
    public ResponseEntity<ChairService.ChairDto> unassign(@PathVariable UUID chairId) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.ok(chairService.unassign(user, chairId));
    }

    @GetMapping("/branches/{branchId}/shift-templates")
    public ResponseEntity<List<ChairService.ShiftTemplateDto>> listTemplates(@PathVariable UUID branchId) {
        AuthenticatedUser user = requireView();
        return ResponseEntity.ok(chairService.listTemplates(user, branchId));
    }

    @PostMapping("/branches/{branchId}/shift-templates")
    public ResponseEntity<ChairService.ShiftTemplateDto> createTemplate(
            @PathVariable UUID branchId,
            @RequestBody ChairService.ShiftTemplateRequest request) {
        AuthenticatedUser user = requireManage();
        return ResponseEntity.status(HttpStatus.CREATED).body(chairService.createTemplate(user, branchId, request));
    }

    @PostMapping("/shift-templates/{templateId}/apply/{barberId}")
    public ResponseEntity<Map<String, Object>> applyTemplate(
            @PathVariable UUID templateId,
            @PathVariable UUID barberId) {
        AuthenticatedUser user = requireManage();
        int applied = chairService.applyTemplateToBarber(user, templateId, barberId);
        return ResponseEntity.ok(Map.of("daysApplied", applied));
    }

    private AuthenticatedUser requireView() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "chairs.view");
        return user;
    }

    private AuthenticatedUser requireManage() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "chairs.manage");
        return user;
    }
}
