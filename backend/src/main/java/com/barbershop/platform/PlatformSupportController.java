package com.barbershop.platform;

import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/platform")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class PlatformSupportController {

    private final PlatformSupportService platformSupportService;

    @GetMapping("/tenants/{organizationId}/users")
    public ResponseEntity<List<PlatformSupportService.UserSummary>> listUsers(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID organizationId) {
        return ResponseEntity.ok(platformSupportService.listTenantUsers(user, organizationId));
    }

    @PostMapping("/tenants/{organizationId}/impersonate")
    public ResponseEntity<PlatformSupportService.SupportSession> impersonate(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID organizationId,
            @RequestBody PlatformSupportService.ImpersonateRequest request) {
        // organizationId path validates context; target must belong to that org (checked via resolved user)
        PlatformSupportService.SupportSession session = platformSupportService.startImpersonation(user, request);
        if (!organizationId.equals(session.getOrganizationId())) {
            throw new IllegalArgumentException("Target user does not belong to this organization");
        }
        return ResponseEntity.ok(session);
    }
}
