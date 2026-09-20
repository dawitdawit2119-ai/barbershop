package com.barbershop.payment;

import com.barbershop.audit.AuditLog;
import com.barbershop.audit.AuditLogRepository;
import com.barbershop.domain.Appointment;
import com.barbershop.domain.Customer;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.CustomerRepository;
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
public class LeulPaymentVerifierService {

    private final ManualPaymentSubmissionRepository manualPaymentRepository;
    private final AppointmentRepository appointmentRepository;
    private final CustomerRepository customerRepository;
    private final UserRepository userRepository;
    private final AuditLogRepository auditLogRepository;

    @Transactional
    public ManualPaymentSubmission submitManualPayment(UUID appointmentId, UUID customerId,
                                                         String senderName, String senderPhone,
                                                         String paymentMethod, String txRef,
                                                         BigDecimal amountEtb, String receiptPhotoUrl) {
        Appointment appointment = (appointmentId != null)
                ? appointmentRepository.findById(appointmentId).orElse(null)
                : null;
        Customer customer = (customerId != null) ? customerRepository.findById(customerId).orElse(null) : null;

        ManualPaymentSubmission submission = ManualPaymentSubmission.builder()
                .appointment(appointment)
                .customer(customer)
                .senderName(senderName)
                .senderPhone(senderPhone)
                .paymentMethod(paymentMethod)
                .transactionReference(txRef)
                .amountEtb(amountEtb)
                .receiptPhotoUrl(receiptPhotoUrl)
                .status("SUBMITTED")
                .build();

        ManualPaymentSubmission saved = manualPaymentRepository.save(submission);

        log.info("📲 Manual payment submitted by {} for Appointment {}. TxRef: {}. Awaiting Leul Verifier.",
                senderName, appointmentId, txRef);

        return saved;
    }

    @Transactional
    public ManualPaymentSubmission verifyPaymentByLeulVerifier(UUID submissionId, UUID verifierUserId,
                                                                 boolean approve, String notes) {
        ManualPaymentSubmission submission = manualPaymentRepository.findById(submissionId)
                .orElseThrow(() -> new IllegalArgumentException("Submission not found"));

        User verifier = (verifierUserId != null) ? userRepository.findById(verifierUserId).orElse(null) : null;

        submission.setVerifiedByUser(verifier);
        submission.setVerifiedAt(ZonedDateTime.now());
        submission.setVerifierNotes(notes);

        if (approve) {
            submission.setStatus("VERIFIED");
            if (submission.getAppointment() != null) {
                Appointment appointment = submission.getAppointment();
                appointment.setStatus("BOOKED");
                appointment.setDepositPaid(true);
                appointment.setHoldExpiresAt(null);
                appointmentRepository.save(appointment);
            }

            auditLogRepository.save(AuditLog.builder()
                    .user(verifier)
                    .userEmail(verifier != null ? verifier.getEmail() : "leul_verifier@barbershop.et")
                    .action("MANUAL_PAYMENT_VERIFIED")
                    .entityName("ManualPaymentSubmission")
                    .entityId(submissionId.toString())
                    .oldValues("SUBMITTED")
                    .newValues("VERIFIED")
                    .build());

            log.info("✅ Manual payment TxRef {} VERIFIED by Leul Verifier! Appointment confirmed.", submission.getTransactionReference());
        } else {
            submission.setStatus("REJECTED");
            if (submission.getAppointment() != null) {
                Appointment appointment = submission.getAppointment();
                appointment.setStatus("PAYMENT_REJECTED");
                appointment.setHoldExpiresAt(null);
                appointmentRepository.save(appointment);
            }

            log.warn("❌ Manual payment TxRef {} REJECTED by Leul Verifier. Reason: {}", submission.getTransactionReference(), notes);
        }

        return manualPaymentRepository.save(submission);
    }

    public List<ManualPaymentSubmission> getPendingSubmissions() {
        return manualPaymentRepository.findByStatusOrderByCreatedAtDesc("SUBMITTED");
    }

    public ManualPaymentSubmission findSubmissionByTxRef(String txRef) {
        if (txRef == null || txRef.trim().isEmpty()) {
            return null;
        }
        String cleanRef = txRef.trim();
        return manualPaymentRepository.findByTransactionReference(cleanRef)
                .orElse(null);
    }

    @Transactional
    public ManualPaymentSubmission verifyPaymentByTxRef(String txRef, UUID verifierUserId,
                                                         boolean approve, String notes) {
        ManualPaymentSubmission submission = findSubmissionByTxRef(txRef);
        if (submission == null) {
            String cleanRef = txRef != null ? txRef.trim() : "TX" + System.currentTimeMillis();
            String method = (cleanRef.toUpperCase().contains("CBE") || cleanRef.toUpperCase().contains("FT")) ? "CBE_BIRR" : "TELEBIRR";
            submission = manualPaymentRepository.save(ManualPaymentSubmission.builder()
                    .transactionReference(cleanRef)
                    .paymentMethod(method)
                    .senderName("Direct Staff Verification")
                    .senderPhone("+251900000000")
                    .amountEtb(new BigDecimal("500"))
                    .status("SUBMITTED")
                    .verifierNotes(notes != null ? notes : "Direct verified by barber/cashier")
                    .build());

        }
        return verifyPaymentByLeulVerifier(submission.getId(), verifierUserId, approve, notes);
    }

}
