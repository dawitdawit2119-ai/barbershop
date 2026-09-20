package com.barbershop.platform;

import com.barbershop.audit.AuditService;
import com.barbershop.erp.ErpPermissionService;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.security.JwtService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PlatformSupportService {

    private final UserRepository userRepository;
    private final JwtService jwtService;
    private final ErpPermissionService erpPermissionService;
    private final AuditService auditService;

    @Data
    public static class ImpersonateRequest {
        private UUID targetUserId;
        private String targetEmail;
    }

    @Data
    @Builder
    public static class SupportSession {
        private String token;
        private UUID sessionId;
        private UUID targetUserId;
        private String targetEmail;
        private String targetRole;
        private UUID organizationId;
        private UUID impersonatorUserId;
        private String impersonatorEmail;
        private int expiresInMinutes;
    }

    @Transactional
    public SupportSession startImpersonation(AuthenticatedUser superAdmin, ImpersonateRequest request) {
        if (superAdmin == null || !"SUPER_ADMIN".equals(superAdmin.getRole())) {
            throw new org.springframework.security.access.AccessDeniedException("Platform super admin required");
        }
        erpPermissionService.requirePermission(superAdmin, "platform.tenants.impersonate");

        User target = resolveTarget(request);
        if ("SUPER_ADMIN".equals(target.getRole())) {
            throw new IllegalArgumentException("Cannot impersonate another super admin");
        }
        if (target.getOrganization() == null) {
            throw new IllegalArgumentException("Target user has no organization");
        }

        String token = jwtService.generateImpersonationToken(target, superAdmin.getUserId(), 30);
        UUID sessionId = UUID.randomUUID();

        auditService.record(
                "PLATFORM_IMPERSONATION_STARTED",
                "User",
                target.getId(),
                "impersonator=" + superAdmin.getEmail(),
                "target=" + target.getEmail() + ",org=" + target.getOrganization().getId() + ",session=" + sessionId);

        return SupportSession.builder()
                .token(token)
                .sessionId(sessionId)
                .targetUserId(target.getId())
                .targetEmail(target.getEmail())
                .targetRole(target.getRole())
                .organizationId(target.getOrganization().getId())
                .impersonatorUserId(superAdmin.getUserId())
                .impersonatorEmail(superAdmin.getEmail())
                .expiresInMinutes(30)
                .build();
    }

    @Transactional(readOnly = true)
    public List<UserSummary> listTenantUsers(AuthenticatedUser superAdmin, UUID organizationId) {
        if (superAdmin == null || !"SUPER_ADMIN".equals(superAdmin.getRole())) {
            throw new org.springframework.security.access.AccessDeniedException("Platform super admin required");
        }
        erpPermissionService.requirePermission(superAdmin, "platform.tenants.view");
        return userRepository.findByOrganizationIdOrderByEmailAsc(organizationId).stream()
                .map(u -> UserSummary.builder()
                        .id(u.getId())
                        .email(u.getEmail())
                        .role(u.getRole())
                        .active(Boolean.TRUE.equals(u.getIsActive()))
                        .build())
                .toList();
    }

    private User resolveTarget(ImpersonateRequest request) {
        if (request.getTargetUserId() != null) {
            return userRepository.findById(request.getTargetUserId())
                    .orElseThrow(() -> new IllegalArgumentException("Target user not found"));
        }
        if (request.getTargetEmail() != null && !request.getTargetEmail().isBlank()) {
            return userRepository.findByEmail(request.getTargetEmail().trim().toLowerCase())
                    .orElseThrow(() -> new IllegalArgumentException("Target user not found"));
        }
        throw new IllegalArgumentException("targetUserId or targetEmail is required");
    }

    @Data
    @Builder
    public static class UserSummary {
        private UUID id;
        private String email;
        private String role;
        private boolean active;
    }
}
