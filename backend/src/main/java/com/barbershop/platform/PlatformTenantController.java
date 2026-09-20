package com.barbershop.platform;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.security.AuthenticatedUser;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/platform/tenants")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class PlatformTenantController {

    private final PlatformTenantService platformTenantService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping
    public ResponseEntity<List<PlatformTenantService.TenantSummary>> listTenants(
            @AuthenticationPrincipal AuthenticatedUser user) {
        requirePlatformView(user);
        return ResponseEntity.ok(platformTenantService.listTenants());
    }

    @PostMapping
    public ResponseEntity<PlatformTenantService.TenantDetail> createTenant(
            @AuthenticationPrincipal AuthenticatedUser user,
            @Valid @RequestBody CreateTenantRequest request) {
        requirePlatformCreate(user);
        return ResponseEntity.status(HttpStatus.CREATED).body(platformTenantService.createTenant(request));
    }

    @GetMapping("/{organizationId}")
    public ResponseEntity<PlatformTenantService.TenantDetail> getTenant(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID organizationId) {
        requirePlatformView(user);
        return ResponseEntity.ok(platformTenantService.getTenant(organizationId));
    }

    @PatchMapping("/{organizationId}/subscription")
    public ResponseEntity<PlatformTenantService.TenantDetail> updateSubscription(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID organizationId,
            @Valid @RequestBody UpdateSubscriptionRequest request) {
        requirePlatformManage(user);
        return ResponseEntity.ok(platformTenantService.updateSubscription(organizationId, request));
    }

    private void requirePlatformView(AuthenticatedUser user) {
        requireSuperAdmin(user);
        erpPermissionService.requirePermission(user, "platform.tenants.view");
    }

    private void requirePlatformManage(AuthenticatedUser user) {
        requireSuperAdmin(user);
        erpPermissionService.requirePermission(user, "platform.tenants.manage");
    }

    private void requirePlatformCreate(AuthenticatedUser user) {
        requireSuperAdmin(user);
        erpPermissionService.requirePermission(user, "platform.tenants.create");
    }

    private void requireSuperAdmin(AuthenticatedUser user) {
        if (user == null || !"SUPER_ADMIN".equals(user.getRole())) {
            throw new org.springframework.security.access.AccessDeniedException("Platform super admin required");
        }
    }
}
