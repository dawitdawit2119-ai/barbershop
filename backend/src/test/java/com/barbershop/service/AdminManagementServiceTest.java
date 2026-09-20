package com.barbershop.service;

import com.barbershop.audit.AuditService;
import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BarberScheduleRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.security.AuthenticatedUser;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.MockedStatic;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AdminManagementServiceTest {

    @Mock private BranchRepository branchRepository;
    @Mock private ServiceRepository serviceRepository;
    @Mock private BarberRepository barberRepository;
    @Mock private BarberScheduleRepository barberScheduleRepository;
    @Mock private TenantAccessService tenantAccessService;
    @Mock private AuditService auditService;
    @Mock private SaasSubscriptionService saasSubscriptionService;

    @InjectMocks
    private AdminManagementService adminManagementService;

    private MockedStatic<SecurityUtils> securityUtils;
    private AuthenticatedUser authUser;

    @BeforeEach
    void setUp() {
        authUser = new AuthenticatedUser(
                UUID.randomUUID(), "owner@test.com", "OWNER",
                UUID.randomUUID(), UUID.randomUUID(), null, true);
        securityUtils = mockStatic(SecurityUtils.class);
        securityUtils.when(SecurityUtils::requireAuthenticated).thenReturn(authUser);
    }

    @AfterEach
    void tearDown() {
        securityUtils.close();
    }

    @Test
    void createService_persistsForBranch() {
        UUID branchId = UUID.randomUUID();
        Branch branch = Branch.builder().id(branchId).name("Bole").area("Bole").build();

        when(tenantAccessService.requireBranchAccess(authUser, branchId)).thenReturn(branch);
        when(serviceRepository.save(any(ServiceEntity.class))).thenAnswer(inv -> {
            ServiceEntity s = inv.getArgument(0);
            s.setId(UUID.randomUUID());
            return s;
        });

        AdminManagementService.UpsertServiceRequest request = new AdminManagementService.UpsertServiceRequest();
        request.setName("Buzz Cut");
        request.setDescription("Quick buzz");
        request.setDurationMinutes(15);
        request.setPriceEtb(BigDecimal.valueOf(300));

        AdminManagementService.ServiceDto dto = adminManagementService.createService(branchId, request);

        assertEquals("Buzz Cut", dto.getName());
        assertEquals(BigDecimal.valueOf(300), dto.getPriceEtb());
    }

    @Test
    void createBarber_seedsDefaultSchedule() {
        UUID branchId = UUID.randomUUID();
        UUID orgId = UUID.randomUUID();
        Organization org = Organization.builder().id(orgId).name("Test Org").build();
        Branch branch = Branch.builder().id(branchId).name("Bole").area("Bole").organization(org).build();

        when(tenantAccessService.requireBranchAccess(authUser, branchId)).thenReturn(branch);
        doNothing().when(saasSubscriptionService).assertCanCreateBarber(orgId);
        when(barberRepository.save(any(Barber.class))).thenAnswer(inv -> {
            Barber b = inv.getArgument(0);
            b.setId(UUID.randomUUID());
            return b;
        });
        when(barberScheduleRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        AdminManagementService.UpsertBarberRequest request = new AdminManagementService.UpsertBarberRequest();
        request.setFullName("New Barber");
        request.setPhone("+251900000000");

        adminManagementService.createBarber(branchId, request);

        verify(barberScheduleRepository, times(7)).save(any());
    }
}

