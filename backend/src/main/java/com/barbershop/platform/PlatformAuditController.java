package com.barbershop.platform;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.CrossOrigin;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/platform/audit")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class PlatformAuditController {

    private final PlatformTenantService platformTenantService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping
    public ResponseEntity<List<PlatformTenantService.AuditEntry>> listPlatformAudit(
            @AuthenticationPrincipal AuthenticatedUser user) {
        requirePlatformView(user);
        return ResponseEntity.ok(platformTenantService.listPlatformAudit());
    }

    private void requirePlatformView(AuthenticatedUser user) {
        if (user == null || !"SUPER_ADMIN".equals(user.getRole())) {
            throw new org.springframework.security.access.AccessDeniedException("Platform super admin required");
        }
        erpPermissionService.requirePermission(user, "platform.tenants.view");
    }
}
