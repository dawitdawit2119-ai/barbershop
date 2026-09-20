package com.barbershop.platform;

import com.barbershop.audit.AuditLog;
import com.barbershop.audit.AuditLogRepository;
import com.barbershop.audit.AuditService;
import com.barbershop.domain.Organization;
import com.barbershop.domain.OrganizationSubscription;
import com.barbershop.domain.SubscriptionInvoice;
import com.barbershop.domain.SubscriptionPlan;
import com.barbershop.identity.OrganizationRegistrationService;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.repository.OrganizationRepository;
import com.barbershop.repository.OrganizationSubscriptionRepository;
import com.barbershop.service.SaasSubscriptionService;
import com.barbershop.service.SubscriptionBillingService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.Comparator;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PlatformTenantService {

    private static final Set<String> VALID_STATUSES = Set.of("TRIAL", "ACTIVE", "GRACE", "SUSPENDED", "CANCELLED");

    private final OrganizationRepository organizationRepository;
    private final OrganizationSubscriptionRepository subscriptionRepository;
    private final UserRepository userRepository;
    private final SaasSubscriptionService saasSubscriptionService;
    private final SubscriptionBillingService subscriptionBillingService;
    private final OrganizationRegistrationService organizationRegistrationService;
    private final AuditService auditService;
    private final AuditLogRepository auditLogRepository;

    @Transactional(readOnly = true)
    public List<TenantSummary> listTenants() {
        return organizationRepository.findAll().stream()
                .map(this::toSummary)
                .sorted(Comparator.comparing(TenantSummary::getOrganizationName, String.CASE_INSENSITIVE_ORDER))
                .toList();
    }

    @Transactional(readOnly = true)
    public TenantDetail getTenant(UUID organizationId) {
        Organization org = organizationRepository.findById(organizationId)
                .orElseThrow(() -> new IllegalArgumentException("Organization not found"));
        return toDetail(org);
    }

    @Transactional
    public TenantDetail createTenant(CreateTenantRequest request) {
        var created = organizationRegistrationService.createOrganization(
                OrganizationRegistrationService.ShopRegisterRequest.builder()
                        .organizationName(request.getOrganizationName().trim())
                        .branchName(request.getBranchName().trim())
                        .area(request.getArea().trim())
                        .ownerEmail(request.getOwnerEmail().trim().toLowerCase())
                        .ownerPassword(request.getOwnerPassword())
                        .build(),
                request.getPlanId());

        auditService.record(
                "PLATFORM_TENANT_CREATED",
                "Organization",
                created.getOrganizationId(),
                null,
                "name=" + request.getOrganizationName().trim() + ",owner=" + created.getOwnerEmail());

        return getTenant(created.getOrganizationId());
    }

    @Transactional
    public TenantDetail updateSubscription(UUID organizationId, UpdateSubscriptionRequest request) {
        saasSubscriptionService.ensureSubscriptionExists(organizationId);
        OrganizationSubscription before = subscriptionRepository.findByOrganizationId(organizationId)
                .orElseThrow(() -> new IllegalArgumentException("Subscription not found"));
        String snapshotBefore = subscriptionSnapshot(before);

        if (request.getPlanId() != null) {
            saasSubscriptionService.adminAssignPlan(organizationId, request.getPlanId());
        }
        if (request.getStatus() != null && !request.getStatus().isBlank()) {
            String status = request.getStatus().trim().toUpperCase();
            if (!VALID_STATUSES.contains(status)) {
                throw new IllegalArgumentException("Invalid subscription status: " + status);
            }
            saasSubscriptionService.adminUpdateStatus(organizationId, status);
        }
        if (request.getExtendTrialDays() != null && request.getExtendTrialDays() > 0) {
            saasSubscriptionService.adminExtendTrial(organizationId, request.getExtendTrialDays());
        }

        OrganizationSubscription after = subscriptionRepository.findByOrganizationId(organizationId)
                .orElseThrow(() -> new IllegalArgumentException("Subscription not found"));
        String snapshotAfter = subscriptionSnapshot(after);

        if (!snapshotBefore.equals(snapshotAfter)) {
            auditService.record(
                    "PLATFORM_SUBSCRIPTION_UPDATED",
                    "OrganizationSubscription",
                    organizationId,
                    snapshotBefore,
                    snapshotAfter);
        }

        return getTenant(organizationId);
    }

    @Transactional(readOnly = true)
    public List<AuditEntry> listPlatformAudit() {
        return auditLogRepository.findTop100ByActionStartingWithOrderByCreatedAtDesc("PLATFORM_").stream()
                .map(this::toAuditEntry)
                .toList();
    }

    private TenantSummary toSummary(Organization org) {
        UUID orgId = org.getId();
        OrganizationSubscription sub = subscriptionRepository.findByOrganizationId(orgId).orElse(null);
        SaasSubscriptionService.UsageReport usage = sub != null
                ? saasSubscriptionService.getUsage(orgId)
                : saasSubscriptionService.getBasicUsage(orgId);

        User owner = userRepository.findByOrganizationIdAndRole(orgId, "OWNER").stream()
                .findFirst()
                .orElse(null);

        SubscriptionPlan plan = sub != null ? sub.getPlan() : null;

        return TenantSummary.builder()
                .organizationId(orgId)
                .organizationName(org.getName())
                .createdAt(org.getCreatedAt())
                .ownerEmail(owner != null ? owner.getEmail() : null)
                .planName(plan != null ? plan.getName() : "NONE")
                .planId(plan != null ? plan.getId() : null)
                .status(sub != null ? sub.getStatus() : "NONE")
                .trialEndsAt(sub != null ? sub.getTrialEndsAt() : null)
                .currentPeriodEnd(sub != null ? sub.getCurrentPeriodEnd() : null)
                .graceEndsAt(sub != null ? sub.getGraceEndsAt() : null)
                .activeBranches(usage.getActiveBranches())
                .activeBarbers(usage.getActiveBarbers())
                .maxBranches(plan != null && plan.getMaxBranches() != null ? plan.getMaxBranches() : 0)
                .maxBarbers(plan != null && plan.getMaxBarbers() != null ? plan.getMaxBarbers() : 0)
                .build();
    }

    private TenantDetail toDetail(Organization org) {
        TenantSummary summary = toSummary(org);
        List<User> staff = userRepository.findByOrganizationIdOrderByEmailAsc(org.getId());
        List<SubscriptionInvoice> invoices = subscriptionBillingService.listInvoices(org.getId());
        String orgId = org.getId().toString();
        List<AuditEntry> recentAudit = auditLogRepository
                .findTop50ByEntityNameAndEntityIdOrderByCreatedAtDesc("Organization", orgId).stream()
                .map(this::toAuditEntry)
                .toList();
        List<AuditEntry> subscriptionAudit = auditLogRepository
                .findTop50ByEntityNameAndEntityIdOrderByCreatedAtDesc("OrganizationSubscription", orgId).stream()
                .map(this::toAuditEntry)
                .toList();
        List<AuditEntry> mergedAudit = java.util.stream.Stream.concat(recentAudit.stream(), subscriptionAudit.stream())
                .sorted(Comparator.comparing(AuditEntry::getCreatedAt, Comparator.nullsLast(Comparator.reverseOrder())))
                .limit(50)
                .toList();

        return TenantDetail.builder()
                .summary(summary)
                .staffCount(staff.size())
                .staff(staff.stream().map(this::toStaffMember).toList())
                .invoices(invoices.stream().map(this::toInvoiceSummary).toList())
                .recentAudit(mergedAudit)
                .build();
    }

    private StaffMember toStaffMember(User user) {
        return StaffMember.builder()
                .id(user.getId())
                .email(user.getEmail())
                .role(user.getRole())
                .active(Boolean.TRUE.equals(user.getIsActive()))
                .build();
    }

    private InvoiceSummary toInvoiceSummary(SubscriptionInvoice invoice) {
        return InvoiceSummary.builder()
                .id(invoice.getId())
                .amountEtb(invoice.getAmountEtb())
                .status(invoice.getStatus())
                .chapaTxRef(invoice.getChapaTxRef())
                .paidAt(invoice.getPaidAt())
                .createdAt(invoice.getCreatedAt())
                .planName(invoice.getPlan() != null ? invoice.getPlan().getName() : null)
                .build();
    }

    private AuditEntry toAuditEntry(AuditLog log) {
        return AuditEntry.builder()
                .id(log.getId())
                .userEmail(log.getUserEmail())
                .action(log.getAction())
                .entityName(log.getEntityName())
                .entityId(log.getEntityId())
                .oldValues(log.getOldValues())
                .newValues(log.getNewValues())
                .createdAt(log.getCreatedAt())
                .build();
    }

    private String subscriptionSnapshot(OrganizationSubscription sub) {
        SubscriptionPlan plan = sub.getPlan();
        return "plan=" + (plan != null ? plan.getName() : "NONE")
                + ",status=" + sub.getStatus()
                + ",trialEndsAt=" + sub.getTrialEndsAt()
                + ",currentPeriodEnd=" + sub.getCurrentPeriodEnd()
                + ",graceEndsAt=" + sub.getGraceEndsAt();
    }

    @Data
    @Builder
    public static class TenantSummary {
        private UUID organizationId;
        private String organizationName;
        private ZonedDateTime createdAt;
        private String ownerEmail;
        private UUID planId;
        private String planName;
        private String status;
        private ZonedDateTime trialEndsAt;
        private ZonedDateTime currentPeriodEnd;
        private ZonedDateTime graceEndsAt;
        private int activeBranches;
        private int activeBarbers;
        private int maxBranches;
        private int maxBarbers;
    }

    @Data
    @Builder
    public static class StaffMember {
        private UUID id;
        private String email;
        private String role;
        private boolean active;
    }

    @Data
    @Builder
    public static class InvoiceSummary {
        private UUID id;
        private BigDecimal amountEtb;
        private String status;
        private String chapaTxRef;
        private ZonedDateTime paidAt;
        private ZonedDateTime createdAt;
        private String planName;
    }

    @Data
    @Builder
    public static class AuditEntry {
        private UUID id;
        private String userEmail;
        private String action;
        private String entityName;
        private String entityId;
        private String oldValues;
        private String newValues;
        private ZonedDateTime createdAt;
    }

    @Data
    @Builder
    public static class TenantDetail {
        private TenantSummary summary;
        private int staffCount;
        private List<StaffMember> staff;
        private List<InvoiceSummary> invoices;
        private List<AuditEntry> recentAudit;
    }
}
