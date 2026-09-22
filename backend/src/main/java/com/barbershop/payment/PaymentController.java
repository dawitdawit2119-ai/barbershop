package com.barbershop.payment;

import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/payment")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class PaymentController {

    private final ChapaPaymentService chapaPaymentService;
    private final com.barbershop.service.SubscriptionBillingService subscriptionBillingService;

    @Data
    public static class InitiatePaymentRequest {
        private UUID appointmentId;
        private BigDecimal amountEtb;
        private String customerEmail;
    }

    @Data
    public static class WebhookPayload {
        private String txRef;
        private String status;
        private String signature;
    }

    @Data
    public static class LinkPosRequest {
        private UUID posOrderId;
    }

    @PostMapping("/initiate")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ChapaPaymentService.PaymentInitiationResponse> initiatePayment(
            @RequestBody InitiatePaymentRequest request) {
        ChapaPaymentService.PaymentInitiationResponse response = chapaPaymentService.initiatePayment(
                request.getAppointmentId(),
                request.getAmountEtb(),
                request.getCustomerEmail()
        );
        return ResponseEntity.ok(response);
    }

    @PostMapping("/deposit")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<ChapaPaymentService.PaymentInitiationResponse> initiateDeposit(
            @RequestBody InitiatePaymentRequest request) {
        return ResponseEntity.ok(chapaPaymentService.initiateDeposit(
                request.getAppointmentId(),
                request.getCustomerEmail()));
    }

    @PostMapping("/webhook/chapa")
    public ResponseEntity<Map<String, String>> chapaWebhook(
            @RequestHeader(value = "x-chapa-signature", required = false) String signature,
            @RequestBody WebhookPayload payload) {
        String txRef = payload.getTxRef();
        if (txRef != null && txRef.startsWith("saas-tx-")) {
            boolean saasOk = subscriptionBillingService.processWebhook(txRef, payload.getStatus());
            if (saasOk) {
                return ResponseEntity.ok(Map.of("status", "SUCCESS", "message", "Subscription payment verified"));
            }
            return ResponseEntity.badRequest().body(Map.of("status", "FAILED", "message", "SaaS webhook failed"));
        }

        boolean verified = chapaPaymentService.processChapaWebhook(
                txRef,
                payload.getStatus(),
                signature != null ? signature : payload.getSignature()
        );

        if (verified) {
            return ResponseEntity.ok(Map.of("status", "SUCCESS", "message", "Payment verified"));
        }
        return ResponseEntity.badRequest().body(Map.of("status", "FAILED", "message", "Webhook processing failed"));
    }

    @GetMapping("/transactions")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'CASHIER', 'BRANCH_MANAGER')")
    public ResponseEntity<List<ChapaPaymentService.PaymentTransactionSummary>> listTransactions() {
        return ResponseEntity.ok(chapaPaymentService.listRecentTransactions());
    }

    @PostMapping("/{transactionId}/refund")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER')")
    public ResponseEntity<PaymentTransaction> refund(
            @PathVariable UUID transactionId,
            @RequestBody(required = false) RefundRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        String reason = request != null ? request.getReason() : null;
        return ResponseEntity.ok(chapaPaymentService.refundPayment(transactionId, user, reason));
    }

    @lombok.Data
    public static class RefundRequest {
        private String reason;
    }

    @PostMapping("/{transactionId}/link-pos")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'CASHIER', 'RECEPTIONIST')")
    public ResponseEntity<Void> linkPos(
            @PathVariable UUID transactionId,
            @RequestBody LinkPosRequest request) {
        chapaPaymentService.linkPaymentToPosOrder(
                transactionId, request.getPosOrderId(), SecurityUtils.requireAuthenticated());
        return ResponseEntity.noContent().build();
    }
}
