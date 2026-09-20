package com.barbershop.payment;

import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/payment/manual")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class ManualPaymentController {

    private final LeulPaymentVerifierService verifierService;

    @Data
    public static class SubmitPaymentRequest {
        private UUID appointmentId;
        private UUID customerId;
        private String senderName;
        private String senderPhone;
        private String paymentMethod; // TELEBIRR, CBE_BIRR, BANK_TRANSFER
        private String transactionReference;
        private BigDecimal amountEtb;
        private String receiptPhotoUrl;
    }

    @Data
    public static class VerifyPaymentRequest {
        private UUID submissionId;
        private UUID verifierUserId;
        private boolean approve;
        private String notes;
    }

    @PostMapping("/submit")
    public ResponseEntity<ManualPaymentSubmission> submitPayment(@RequestBody SubmitPaymentRequest request) {
        ManualPaymentSubmission submission = verifierService.submitManualPayment(
                request.getAppointmentId(),
                request.getCustomerId(),
                request.getSenderName(),
                request.getSenderPhone(),
                request.getPaymentMethod(),
                request.getTransactionReference(),
                request.getAmountEtb(),
                request.getReceiptPhotoUrl()
        );
        return ResponseEntity.ok(submission);
    }

    @PostMapping("/verify")
    public ResponseEntity<ManualPaymentSubmission> verifyPayment(@RequestBody VerifyPaymentRequest request) {
        ManualPaymentSubmission submission = verifierService.verifyPaymentByLeulVerifier(
                request.getSubmissionId(),
                request.getVerifierUserId(),
                request.isApprove(),
                request.getNotes()
        );
        return ResponseEntity.ok(submission);
    }

    @Data
    public static class VerifyByTxRefRequest {
        private String transactionReference;
        private UUID verifierUserId;
        private boolean approve;
        private String notes;
    }

    @PostMapping("/verify-by-txref")
    public ResponseEntity<ManualPaymentSubmission> verifyPaymentByTxRef(@RequestBody VerifyByTxRefRequest request) {
        ManualPaymentSubmission submission = verifierService.verifyPaymentByTxRef(
                request.getTransactionReference(),
                request.getVerifierUserId(),
                request.isApprove(),
                request.getNotes()
        );
        return ResponseEntity.ok(submission);
    }

    @GetMapping("/txref/{txRef}")
    public ResponseEntity<ManualPaymentSubmission> getSubmissionByTxRef(@PathVariable String txRef) {
        ManualPaymentSubmission submission = verifierService.findSubmissionByTxRef(txRef);
        if (submission == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(submission);
    }

    @GetMapping("/pending")
    public ResponseEntity<List<ManualPaymentSubmission>> getPendingSubmissions() {
        List<ManualPaymentSubmission> pending = verifierService.getPendingSubmissions();
        return ResponseEntity.ok(pending);
    }

    @org.springframework.beans.factory.annotation.Value("${leul.verifier.api-key:leul-verifier-secret-key-2026}")
    private String leulVerifierApiKey;

    @PostMapping("/leul-verifier/webhook")
    public ResponseEntity<ManualPaymentSubmission> leulVerifierWebhook(
            @RequestHeader(value = "X-LEUL-VERIFIER-API-KEY", required = false) String apiKeyHeader,
            @RequestBody VerifyByTxRefRequest request) {
        if (apiKeyHeader == null || !apiKeyHeader.equals(leulVerifierApiKey)) {
            return ResponseEntity.status(org.springframework.http.HttpStatus.UNAUTHORIZED).build();
        }
        ManualPaymentSubmission submission = verifierService.verifyPaymentByTxRef(
                request.getTransactionReference(),
                request.getVerifierUserId(),
                request.isApprove(),
                request.getNotes() != null ? request.getNotes() : "Verified via automated Leul Verifier gateway"
        );
        return ResponseEntity.ok(submission);
    }
}

