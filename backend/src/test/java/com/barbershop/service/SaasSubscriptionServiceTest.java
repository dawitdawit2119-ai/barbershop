package com.barbershop.service;

import com.barbershop.domain.Organization;
import com.barbershop.domain.OrganizationSubscription;
import com.barbershop.domain.SubscriptionPlan;
import com.barbershop.repository.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class SaasSubscriptionServiceTest {

    @Mock
    private SubscriptionPlanRepository subscriptionPlanRepository;
    @Mock
    private OrganizationSubscriptionRepository subscriptionRepository;
    @Mock
    private BranchRepository branchRepository;
    @Mock
    private BarberRepository barberRepository;
    @Mock
    private OrganizationRepository organizationRepository;

    @InjectMocks
    private SaasSubscriptionService saasSubscriptionService;

    @Test
    void assertCanCreateBranch_blocksAtLimit() {
        UUID orgId = UUID.randomUUID();
        SubscriptionPlan plan = SubscriptionPlan.builder()
                .name("STARTER")
                .maxBranches(1)
                .maxBarbers(5)
                .build();
        Organization org = Organization.builder().id(orgId).name("Test").build();
        OrganizationSubscription sub = OrganizationSubscription.builder()
                .organization(org)
                .plan(plan)
                .status("ACTIVE")
                .build();

        when(subscriptionRepository.findByOrganizationId(orgId)).thenReturn(Optional.of(sub));
        when(branchRepository.findByOrganizationIdAndIsActiveTrue(orgId)).thenReturn(List.of(mock(), mock()));

        assertThrows(IllegalStateException.class, () -> saasSubscriptionService.assertCanCreateBranch(orgId));
    }

    @Test
    void assignTrialPlan_createsStarterSubscription() {
        UUID orgId = UUID.randomUUID();
        SubscriptionPlan starter = SubscriptionPlan.builder()
                .id(UUID.randomUUID())
                .name("STARTER")
                .maxBranches(1)
                .maxBarbers(5)
                .monthlyPriceEtb(new BigDecimal("1500"))
                .build();

        when(subscriptionRepository.findByOrganizationId(orgId)).thenReturn(Optional.empty());
        when(subscriptionPlanRepository.findAll()).thenReturn(List.of(starter));
        when(organizationRepository.getReferenceById(orgId)).thenReturn(Organization.builder().id(orgId).build());
        when(subscriptionRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        OrganizationSubscription created = saasSubscriptionService.assignTrialPlan(orgId);

        assertEquals("TRIAL", created.getStatus());
        assertEquals("STARTER", created.getPlan().getName());
        verify(subscriptionRepository).save(any(OrganizationSubscription.class));
    }
}
