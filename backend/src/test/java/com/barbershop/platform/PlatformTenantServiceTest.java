package com.barbershop.platform;

import com.barbershop.audit.AuditLogRepository;
import com.barbershop.audit.AuditService;
import com.barbershop.domain.Organization;
import com.barbershop.domain.OrganizationSubscription;
import com.barbershop.domain.SubscriptionPlan;
import com.barbershop.identity.OrganizationRegistrationService;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.repository.OrganizationRepository;
import com.barbershop.repository.OrganizationSubscriptionRepository;
import com.barbershop.service.SaasSubscriptionService;
import com.barbershop.service.SubscriptionBillingService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class PlatformTenantServiceTest {

    @Mock private OrganizationRepository organizationRepository;
    @Mock private OrganizationSubscriptionRepository subscriptionRepository;
    @Mock private UserRepository userRepository;
    @Mock private SaasSubscriptionService saasSubscriptionService;
    @Mock private SubscriptionBillingService subscriptionBillingService;
    @Mock private OrganizationRegistrationService organizationRegistrationService;
    @Mock private AuditService auditService;
    @Mock private AuditLogRepository auditLogRepository;

    @InjectMocks
    private PlatformTenantService platformTenantService;

    @Test
    void listTenants_returnsSummaries() {
        UUID orgId = UUID.randomUUID();
        Organization org = Organization.builder().id(orgId).name("Kemekem").build();
        SubscriptionPlan plan = SubscriptionPlan.builder().id(UUID.randomUUID()).name("ENTERPRISE").maxBranches(10).maxBarbers(50).build();
        OrganizationSubscription sub = OrganizationSubscription.builder().organization(org).plan(plan).status("ACTIVE").build();

        when(organizationRepository.findAll()).thenReturn(List.of(org));
        when(subscriptionRepository.findByOrganizationId(orgId)).thenReturn(Optional.of(sub));
        when(saasSubscriptionService.getUsage(orgId)).thenReturn(
                SaasSubscriptionService.UsageReport.builder().organizationId(orgId).activeBranches(3).activeBarbers(8).build());
        when(userRepository.findByOrganizationIdAndRole(orgId, "OWNER")).thenReturn(
                List.of(User.builder().email("owner@kemekem.et").build()));

        List<PlatformTenantService.TenantSummary> tenants = platformTenantService.listTenants();

        assertEquals(1, tenants.size());
        assertEquals("Kemekem", tenants.get(0).getOrganizationName());
        assertEquals("ACTIVE", tenants.get(0).getStatus());
        assertEquals("owner@kemekem.et", tenants.get(0).getOwnerEmail());
    }

    @Test
    void updateSubscription_recordsAuditWhenChanged() {
        UUID orgId = UUID.randomUUID();
        Organization org = Organization.builder().id(orgId).name("Kemekem").build();
        SubscriptionPlan plan = SubscriptionPlan.builder().id(UUID.randomUUID()).name("STARTER").maxBranches(1).maxBarbers(3).build();
        OrganizationSubscription sub = OrganizationSubscription.builder()
                .organization(org)
                .plan(plan)
                .status("TRIAL")
                .build();

        when(saasSubscriptionService.ensureSubscriptionExists(orgId)).thenReturn(sub);
        when(subscriptionRepository.findByOrganizationId(orgId)).thenReturn(Optional.of(sub));
        when(saasSubscriptionService.adminUpdateStatus(orgId, "SUSPENDED")).thenAnswer(invocation -> {
            sub.setStatus("SUSPENDED");
            return sub;
        });
        when(organizationRepository.findById(orgId)).thenReturn(Optional.of(org));
        when(userRepository.findByOrganizationIdAndRole(orgId, "OWNER")).thenReturn(List.of());
        when(userRepository.findByOrganizationIdOrderByEmailAsc(orgId)).thenReturn(List.of());
        when(subscriptionBillingService.listInvoices(orgId)).thenReturn(List.of());
        when(auditLogRepository.findTop50ByEntityNameAndEntityIdOrderByCreatedAtDesc(anyString(), eq(orgId.toString())))
                .thenReturn(List.of());
        when(saasSubscriptionService.getUsage(orgId)).thenReturn(
                SaasSubscriptionService.UsageReport.builder().organizationId(orgId).activeBranches(1).activeBarbers(1).build());

        UpdateSubscriptionRequest request = new UpdateSubscriptionRequest();
        request.setStatus("SUSPENDED");

        platformTenantService.updateSubscription(orgId, request);

        verify(saasSubscriptionService).adminUpdateStatus(orgId, "SUSPENDED");
        verify(auditService).record(eq("PLATFORM_SUBSCRIPTION_UPDATED"), eq("OrganizationSubscription"), eq(orgId), anyString(), anyString());
    }
}
