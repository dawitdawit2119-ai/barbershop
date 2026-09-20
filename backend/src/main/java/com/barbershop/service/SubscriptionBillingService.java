package com.barbershop.service;

import com.barbershop.domain.Organization;
import com.barbershop.domain.SubscriptionInvoice;
import com.barbershop.domain.SubscriptionPlan;
import com.barbershop.payment.ChapaApiClient;
import com.barbershop.repository.OrganizationRepository;
import com.barbershop.repository.SubscriptionInvoiceRepository;
import com.barbershop.repository.SubscriptionPlanRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class SubscriptionBillingService {

    private final SubscriptionInvoiceRepository invoiceRepository;
    private final SubscriptionPlanRepository planRepository;
    private final OrganizationRepository organizationRepository;
    private final SaasSubscriptionService saasSubscriptionService;
    private final ChapaApiClient chapaApiClient;

    @Transactional(readOnly = true)
    public List<SubscriptionInvoice> listInvoices(UUID organizationId) {
        return invoiceRepository.findByOrganizationIdOrderByCreatedAtDesc(organizationId);
    }

    @Transactional
    public CheckoutResponse initiateCheckout(UUID organizationId, UUID planId, String customerEmail) {
        Organization org = organizationRepository.findById(organizationId)
                .orElseThrow(() -> new IllegalArgumentException("Organization not found"));
        SubscriptionPlan plan = planRepository.findById(planId)
                .orElseThrow(() -> new IllegalArgumentException("Plan not found"));

        saasSubscriptionService.changePlan(organizationId, planId);

        ZonedDateTime now = ZonedDateTime.now();
        String txRef = "saas-tx-" + UUID.randomUUID();

        SubscriptionInvoice invoice = SubscriptionInvoice.builder()
                .organization(org)
                .plan(plan)
                .amountEtb(plan.getMonthlyPriceEtb())
                .status("PENDING")
                .chapaTxRef(txRef)
                .periodStart(now)
                .periodEnd(now.plusDays(SaasSubscriptionService.BILLING_PERIOD_DAYS))
                .build();
        invoiceRepository.save(invoice);

        ChapaApiClient.InitializeResponse chapa = chapaApiClient.initialize(
                txRef, plan.getMonthlyPriceEtb(), customerEmail);

        log.info("Initiated SaaS checkout for org {} plan {} txRef={}", organizationId, plan.getName(), txRef);

        return CheckoutResponse.builder()
                .invoiceId(invoice.getId())
                .txRef(txRef)
                .checkoutUrl(chapa.getCheckoutUrl())
                .amountEtb(plan.getMonthlyPriceEtb())
                .planName(plan.getName())
                .status("PENDING")
                .build();
    }

    @Transactional
    public boolean processWebhook(String txRef, String status) {
        if (txRef == null || !txRef.startsWith("saas-tx-")) {
            return false;
        }
        if (!"success".equalsIgnoreCase(status)) {
            return false;
        }

        SubscriptionInvoice invoice = invoiceRepository.findByChapaTxRef(txRef).orElse(null);
        if (invoice == null || "PAID".equals(invoice.getStatus())) {
            return false;
        }

        invoice.setStatus("PAID");
        invoice.setPaidAt(ZonedDateTime.now());
        invoiceRepository.save(invoice);

        saasSubscriptionService.activatePaidPeriod(
                invoice.getOrganization().getId(),
                invoice.getPlan(),
                invoice.getPeriodStart() != null ? invoice.getPeriodStart() : ZonedDateTime.now());

        log.info("SaaS invoice {} paid for org {}", invoice.getId(), invoice.getOrganization().getId());
        return true;
    }

    @Data
    @Builder
    public static class CheckoutResponse {
        private UUID invoiceId;
        private String txRef;
        private String checkoutUrl;
        private BigDecimal amountEtb;
        private String planName;
        private String status;
    }
}
