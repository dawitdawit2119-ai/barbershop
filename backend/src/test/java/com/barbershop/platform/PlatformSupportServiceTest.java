package com.barbershop.platform;

import com.barbershop.audit.AuditService;
import com.barbershop.domain.Organization;
import com.barbershop.erp.ErpPermissionService;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.security.JwtService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class PlatformSupportServiceTest {

    @Mock private UserRepository userRepository;
    @Mock private JwtService jwtService;
    @Mock private ErpPermissionService erpPermissionService;
    @Mock private AuditService auditService;

    @InjectMocks
    private PlatformSupportService platformSupportService;

    @Test
    void startImpersonation_issuesSupportToken() {
        UUID superAdminId = UUID.randomUUID();
        UUID orgId = UUID.randomUUID();
        UUID targetId = UUID.randomUUID();

        AuthenticatedUser superAdmin = new AuthenticatedUser(
                superAdminId, "superadmin@barbershop.et", "SUPER_ADMIN", null, null, null, true);

        Organization org = Organization.builder().id(orgId).name("Kemekem").build();
        User target = User.builder()
                .id(targetId)
                .email("admin@kemekem.et")
                .role("ADMIN")
                .organization(org)
                .isActive(true)
                .build();

        PlatformSupportService.ImpersonateRequest request = new PlatformSupportService.ImpersonateRequest();
        request.setTargetUserId(targetId);

        when(userRepository.findById(targetId)).thenReturn(Optional.of(target));
        when(jwtService.generateImpersonationToken(eq(target), eq(superAdminId), eq(30L)))
                .thenReturn("impersonation-jwt");

        PlatformSupportService.SupportSession session =
                platformSupportService.startImpersonation(superAdmin, request);

        assertEquals("impersonation-jwt", session.getToken());
        assertEquals(targetId, session.getTargetUserId());
        assertEquals(orgId, session.getOrganizationId());
        assertEquals(superAdminId, session.getImpersonatorUserId());
        assertEquals(30, session.getExpiresInMinutes());
        verify(erpPermissionService).requirePermission(superAdmin, "platform.tenants.impersonate");
        verify(auditService).record(eq("PLATFORM_IMPERSONATION_STARTED"), eq("User"), eq(targetId), anyString(), anyString());
    }

    @Test
    void startImpersonation_blocksSuperAdminTarget() {
        AuthenticatedUser superAdmin = new AuthenticatedUser(
                UUID.randomUUID(), "superadmin@barbershop.et", "SUPER_ADMIN", null, null, null, true);
        User target = User.builder()
                .id(UUID.randomUUID())
                .email("other@barbershop.et")
                .role("SUPER_ADMIN")
                .build();
        PlatformSupportService.ImpersonateRequest request = new PlatformSupportService.ImpersonateRequest();
        request.setTargetUserId(target.getId());
        when(userRepository.findById(target.getId())).thenReturn(Optional.of(target));

        assertThrows(IllegalArgumentException.class,
                () -> platformSupportService.startImpersonation(superAdmin, request));
    }
}
