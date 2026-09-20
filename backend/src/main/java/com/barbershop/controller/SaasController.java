package com.barbershop.controller;

import com.barbershop.domain.SubscriptionInvoice;
import com.barbershop.domain.SubscriptionPlan;
import com.barbershop.erp.ErpPermissionService;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.SaasSubscriptionService;
import com.barbershop.service.SubscriptionBillingService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/saas")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class SaasController {

    private final SaasSubscriptionService saasSubscriptionService;
    private final SubscriptionBillingService subscriptionBillingService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping("/plans")
    public ResponseEntity<List<SubscriptionPlan>> listPlans() {
        return ResponseEntity.ok(saasSubscriptionService.listPlans());
    }

    @GetMapping("/subscription")
    public ResponseEntity<SaasSubscriptionService.SubscriptionSnapshot> subscription(
            @AuthenticationPrincipal AuthenticatedUser user) {
        requireOrgUser(user);
        erpPermissionService.requirePermission(user, "billing.view");
        return ResponseEntity.ok(saasSubscriptionService.getSubscription(user.getOrganizationId()));
    }

    @GetMapping("/usage")
    public ResponseEntity<SaasSubscriptionService.UsageReport> usage(
            @AuthenticationPrincipal AuthenticatedUser user) {
        requireOrgUser(user);
        erpPermissionService.requirePermission(user, "billing.view");
        return ResponseEntity.ok(saasSubscriptionService.getUsage(user.getOrganizationId()));
    }

    @GetMapping("/invoices")
    public ResponseEntity<List<SubscriptionInvoice>> invoices(
            @AuthenticationPrincipal AuthenticatedUser user) {
        requireOrgUser(user);
        erpPermissionService.requirePermission(user, "billing.view");
        return ResponseEntity.ok(subscriptionBillingService.listInvoices(user.getOrganizationId()));
    }

    @PostMapping("/checkout")
    public ResponseEntity<SubscriptionBillingService.CheckoutResponse> checkout(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody CheckoutRequest request) {
        requireOrgUser(user);
        erpPermissionService.requirePermission(user, "billing.manage");
        return ResponseEntity.ok(subscriptionBillingService.initiateCheckout(
                user.getOrganizationId(),
                request.getPlanId(),
                request.getCustomerEmail() != null ? request.getCustomerEmail() : user.getEmail()));
    }

    @PatchMapping("/plan")
    public ResponseEntity<SaasSubscriptionService.SubscriptionSnapshot> changePlan(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody ChangePlanRequest request) {
        requireOrgUser(user);
        erpPermissionService.requirePermission(user, "billing.manage");
        saasSubscriptionService.changePlan(user.getOrganizationId(), request.getPlanId());
        return ResponseEntity.ok(saasSubscriptionService.getSubscription(user.getOrganizationId()));
    }

    @PostMapping("/webhook/chapa")
    public ResponseEntity<Map<String, String>> saasWebhook(@RequestBody WebhookPayload payload) {
        boolean ok = subscriptionBillingService.processWebhook(payload.getTxRef(), payload.getStatus());
        if (ok) {
            return ResponseEntity.ok(Map.of("status", "SUCCESS"));
        }
        return ResponseEntity.badRequest().body(Map.of("status", "FAILED"));
    }

    private void requireOrgUser(AuthenticatedUser user) {
        if (user == null || user.getOrganizationId() == null) {
            throw new IllegalStateException("Organization context required");
        }
    }

    @Data
    public static class CheckoutRequest {
        private UUID planId;
        private String customerEmail;
    }

    @Data
    public static class ChangePlanRequest {
        private UUID planId;
    }

    @Data
    public static class WebhookPayload {
        private String txRef;
        private String status;
    }
}
