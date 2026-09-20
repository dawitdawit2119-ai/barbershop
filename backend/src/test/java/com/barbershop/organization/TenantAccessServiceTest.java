package com.barbershop.organization;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.repository.WalkinQueueRepository;
import com.barbershop.security.AuthenticatedUser;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;

import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class TenantAccessServiceTest {

    @Mock private UserRepository userRepository;
    @Mock private BranchRepository branchRepository;
    @Mock private BarberRepository barberRepository;
    @Mock private ServiceRepository serviceRepository;
    @Mock private AppointmentRepository appointmentRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private WalkinQueueRepository walkinQueueRepository;

    @InjectMocks
    private TenantAccessService tenantAccessService;

    private UUID orgA;
    private UUID orgB;
    private UUID branchA;
    private UUID userId;
    private AuthenticatedUser authUser;

    @BeforeEach
    void setUp() {
        orgA = UUID.randomUUID();
        orgB = UUID.randomUUID();
        branchA = UUID.randomUUID();
        userId = UUID.randomUUID();
        authUser = new AuthenticatedUser(userId, "owner@test.com", "OWNER", orgA, branchA, null, true);
    }

    @Test
    void requireBranchInOrganization_rejectsCrossTenantAccess() {
        Organization orgBEntity = Organization.builder().id(orgB).name("Org B").build();
        Branch branch = Branch.builder().id(branchA).organization(orgBEntity).build();
        when(branchRepository.findById(branchA)).thenReturn(Optional.of(branch));

        assertThrows(AccessDeniedException.class,
                () -> tenantAccessService.requireBranchInOrganization(orgA, branchA));
    }

    @Test
    void requireServiceInOrganization_allowsMatchingOrg() {
        Organization org = Organization.builder().id(orgA).name("Org A").build();
        Branch branch = Branch.builder().id(branchA).organization(org).build();
        UUID serviceId = UUID.randomUUID();
        ServiceEntity service = ServiceEntity.builder().id(serviceId).branch(branch).build();

        when(serviceRepository.findById(serviceId)).thenReturn(Optional.of(service));

        ServiceEntity result = tenantAccessService.requireServiceInOrganization(orgA, serviceId);
        assertEquals(serviceId, result.getId());
    }

    @Test
    void requireBarberAccess_rejectsBranchManagerOnOtherBranch() {
        UUID otherBranch = UUID.randomUUID();
        Organization org = Organization.builder().id(orgA).name("Org A").build();
        Branch barberBranch = Branch.builder().id(otherBranch).organization(org).build();
        UUID barberId = UUID.randomUUID();
        Barber barber = Barber.builder().id(barberId).branch(barberBranch).build();

        User user = User.builder()
                .id(userId)
                .email("manager@test.com")
                .role("BRANCH_MANAGER")
                .organization(org)
                .branch(Branch.builder().id(branchA).organization(org).build())
                .isActive(true)
                .build();

        AuthenticatedUser manager = new AuthenticatedUser(
                userId, "manager@test.com", "BRANCH_MANAGER", orgA, branchA, null, true);

        when(userRepository.findById(userId)).thenReturn(Optional.of(user));
        when(barberRepository.findById(barberId)).thenReturn(Optional.of(barber));
        when(branchRepository.findById(otherBranch)).thenReturn(Optional.of(barberBranch));

        assertThrows(AccessDeniedException.class,
                () -> tenantAccessService.requireBarberAccess(manager, barberId));
    }
}
