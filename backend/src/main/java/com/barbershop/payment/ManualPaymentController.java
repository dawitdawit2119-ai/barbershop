package com.barbershop.payment;

import com.barbershop.domain.Appointment;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/payment/manual")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class ManualPaymentController {

    private final LeulPaymentVerifierService verifierService;
    private final ManualPaymentSubmissionRepository submissionRepository;
    private final TenantAccessService tenantAccessService;
    private final UserRepository userRepository;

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
        /** Ignored: the verifier is always the authenticated principal. Kept for older clients. */
        private UUID verifierUserId;
        private boolean approve;
        private String notes;
    }

    /** Customer-facing view of a submission (no lazy entity graph, no verifier identity). */
    @Data
    @Builder
    public static class SubmissionStatusDto {
        private UUID id;
        private UUID appointmentId;
        private ZonedDateTime appointmentStart;
        private String serviceName;
        private String paymentMethod;
        private String transactionReference;
        private BigDecimal amountEtb;
        private String status;
        private String verifierNotes;
        private ZonedDateTime createdAt;
        private ZonedDateTime verifiedAt;
    }

    @PostMapping("/submit")
    public ResponseEntity<ManualPaymentSubmission> submitPayment(@RequestBody SubmitPaymentRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();

        UUID customerId = request.getCustomerId();
        if ("CUSTOMER".equals(user.getRole())) {
            // Customers may only submit for themselves and for their own appointments.
            UUID ownCustomerId = resolveCustomerId(user);
            if (ownCustomerId == null) {
                throw new AccessDeniedException("No customer profile linked to this account");
            }
            customerId = ownCustomerId;
        }
        if (request.getAppointmentId() != null) {
            tenantAccessService.requireAppointmentAccess(user, request.getAppointmentId());
        }

        ManualPaymentSubmission submission = verifierService.submitManualPayment(
                request.getAppointmentId(),
                customerId,
                request.getSenderName(),
                request.getSenderPhone(),
                request.getPaymentMethod(),
                request.getTransactionReference(),
                request.getAmountEtb(),
                request.getReceiptPhotoUrl()
        );
        return ResponseEntity.ok(submission);
    }

    /** The signed-in customer's own submissions, newest first, with verification outcome. */
    @GetMapping("/mine")
    public ResponseEntity<List<SubmissionStatusDto>> mySubmissions() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        UUID customerId = resolveCustomerId(user);
        if (customerId == null) {
            return ResponseEntity.ok(List.of());
        }
        List<SubmissionStatusDto> result = submissionRepository
                .findTop50ByCustomerIdOrderByCreatedAtDesc(customerId)
                .stream()
                .map(this::toStatusDto)
                .toList();
        return ResponseEntity.ok(result);
    }

    @PostMapping("/verify")
    public ResponseEntity<ManualPaymentSubmission> verifyPayment(@RequestBody VerifyPaymentRequest request) {
        AuthenticatedUser user = requireVerifier();
        ManualPaymentSubmission submission = verifierService.verifyPaymentByLeulVerifier(
                request.getSubmissionId(),
                user.getUserId(),
                request.isApprove(),
                request.getNotes()
        );
        return ResponseEntity.ok(submission);
    }

    @Data
    public static class VerifyByTxRefRequest {
        private String transactionReference;
        /** Ignored for authenticated calls; the principal is recorded as verifier. */
        private UUID verifierUserId;
        private boolean approve;
        private String notes;
    }

    @PostMapping("/verify-by-txref")
    public ResponseEntity<ManualPaymentSubmission> verifyPaymentByTxRef(@RequestBody VerifyByTxRefRequest request) {
        AuthenticatedUser user = requireVerifier();
        ManualPaymentSubmission submission = verifierService.verifyPaymentByTxRef(
                request.getTransactionReference(),
                user.getUserId(),
                request.isApprove(),
                request.getNotes()
        );
        return ResponseEntity.ok(submission);
    }

    @GetMapping("/txref/{txRef}")
    public ResponseEntity<ManualPaymentSubmission> getSubmissionByTxRef(@PathVariable String txRef) {
        requireVerifier();
        ManualPaymentSubmission submission = verifierService.findSubmissionByTxRef(txRef);
        if (submission == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(submission);
    }

    @GetMapping("/pending")
    public ResponseEntity<List<ManualPaymentSubmission>> getPendingSubmissions() {
        requireVerifier();
        List<ManualPaymentSubmission> pending = verifierService.getPendingSubmissions();
        return ResponseEntity.ok(pending);
    }

    @org.springframework.beans.factory.annotation.Value("${leul.verifier.api-key:}")
    private String leulVerifierApiKey;

    @PostMapping("/leul-verifier/webhook")
    public ResponseEntity<ManualPaymentSubmission> leulVerifierWebhook(
            @RequestHeader(value = "X-LEUL-VERIFIER-API-KEY", required = false) String apiKeyHeader,
            @RequestBody VerifyByTxRefRequest request) {
        // Webhook is disabled unless an API key is configured; never fall back to a built-in default.
        if (leulVerifierApiKey == null || leulVerifierApiKey.isBlank()
                || apiKeyHeader == null || !apiKeyHeader.equals(leulVerifierApiKey)) {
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

    // ---- helpers -------------------------------------------------------------------------

    private static final List<String> VERIFIER_ROLES =
            List.of("RECEPTIONIST", "CASHIER", "BARBER", "BRANCH_MANAGER", "ADMIN", "OWNER", "SUPER_ADMIN");

    private AuthenticatedUser requireVerifier() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        if (!VERIFIER_ROLES.contains(user.getRole())) {
            throw new AccessDeniedException("Only staff can verify payments");
        }
        return user;
    }

    private UUID resolveCustomerId(AuthenticatedUser user) {
        if (user.getCustomerId() != null) {
            return user.getCustomerId();
        }
        User entity = userRepository.findById(user.getUserId()).orElse(null);
        return entity != null && entity.getCustomer() != null ? entity.getCustomer().getId() : null;
    }

    private SubmissionStatusDto toStatusDto(ManualPaymentSubmission s) {
        Appointment appt = s.getAppointment();
        return SubmissionStatusDto.builder()
                .id(s.getId())
                .appointmentId(appt != null ? appt.getId() : null)
                .appointmentStart(appt != null ? appt.getStartTime() : null)
                .serviceName(appt != null && appt.getService() != null ? appt.getService().getName() : null)
                .paymentMethod(s.getPaymentMethod())
                .transactionReference(s.getTransactionReference())
                .amountEtb(s.getAmountEtb())
                .status(s.getStatus())
                .verifierNotes(s.getVerifierNotes())
                .createdAt(s.getCreatedAt())
                .verifiedAt(s.getVerifiedAt())
                .build();
    }
}
