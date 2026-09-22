package com.barbershop.payment;

import com.barbershop.audit.AuditService;
import com.barbershop.observability.BusinessMetrics;
import com.barbershop.domain.Appointment;
import com.barbershop.domain.PosOrder;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.PosOrderRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class ChapaPaymentService {

    private final PaymentTransactionRepository paymentRepository;
    private final AppointmentRepository appointmentRepository;
    private final PosOrderRepository posOrderRepository;
    private final ChapaSignatureVerifier signatureVerifier;
    private final ChapaApiClient chapaApiClient;
    private final AuditService auditService;
    private final TenantAccessService tenantAccessService;
    private final BusinessMetrics businessMetrics;

    @Value("${chapa.mock-mode:true}")
    private boolean mockMode;

    @Data
    @Builder
    public static class PaymentInitiationResponse {
        private String txRef;
        private String checkoutUrl;
        private String status;
        private BigDecimal amountEtb;
        private boolean deposit;
    }

    @Transactional
    public PaymentInitiationResponse initiatePayment(UUID appointmentId, BigDecimal amountEtb, String customerEmail) {
        AuthenticatedUser authUser = SecurityUtils.requireAuthenticated();
        Appointment appointment = tenantAccessService.requireAppointmentAccess(authUser, appointmentId);

        if (!"PENDING_PAYMENT".equals(appointment.getStatus()) && !"BOOKED".equals(appointment.getStatus())) {
            throw new IllegalStateException("Appointment is not eligible for payment");
        }

        boolean isDeposit = appointment.getDepositEtb() != null
                && appointment.getDepositEtb().compareTo(BigDecimal.ZERO) > 0
                && !Boolean.TRUE.equals(appointment.getDepositPaid());

        BigDecimal chargeAmount = isDeposit ? appointment.getDepositEtb() : amountEtb;
        if (chargeAmount == null || chargeAmount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("Payment amount must be positive");
        }

        String txRef = "chapa-tx-" + UUID.randomUUID();
        ChapaApiClient.InitializeResponse chapaResponse =
                chapaApiClient.initialize(txRef, chargeAmount, customerEmail);

        PaymentTransaction transaction = PaymentTransaction.builder()
                .appointment(appointment)
                .txRef(txRef)
                .provider("CHAPA")
                .amountEtb(chargeAmount)
                .status("PENDING")
                .idempotencyKey("idempotency-" + txRef)
                .build();

        paymentRepository.save(transaction);
        log.info("Initiated Chapa checkout for appointment {}. TxRef: {}, deposit={}", appointmentId, txRef, isDeposit);

        return PaymentInitiationResponse.builder()
                .txRef(txRef)
                .checkoutUrl(chapaResponse.getCheckoutUrl())
                .status("PENDING")
                .amountEtb(chargeAmount)
                .deposit(isDeposit)
                .build();
    }

    @Transactional
    public PaymentInitiationResponse initiateDeposit(UUID appointmentId, String customerEmail) {
        Appointment appointment = tenantAccessService.requireAppointmentAccess(
                SecurityUtils.requireAuthenticated(), appointmentId);
        if (appointment.getDepositEtb() == null || appointment.getDepositEtb().compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalStateException("No deposit configured for this appointment");
        }
        appointment.setStatus("PENDING_PAYMENT");
        appointmentRepository.save(appointment);
        return initiatePayment(appointmentId, appointment.getDepositEtb(), customerEmail);
    }

    @Transactional
    public boolean processChapaWebhook(String txRef, String status, String signature) {
        if (!signatureVerifier.verify(txRef, status, signature)) {
            log.error("Chapa webhook signature verification failed for txRef: {}", txRef);
            auditService.record("PAYMENT_WEBHOOK_REJECTED", "PaymentTransaction", txRef,
                    null, "Invalid signature");
            return false;
        }

        Optional<PaymentTransaction> txOpt = paymentRepository.findByTxRef(txRef);
        if (txOpt.isEmpty()) {
            log.error("Received webhook for unknown tx_ref: {}", txRef);
            return false;
        }

        PaymentTransaction tx = txOpt.get();
        if ("SUCCESS".equals(tx.getStatus()) || "REFUNDED".equals(tx.getStatus())) {
            log.info("Idempotency safeguard: txRef {} already processed as {}", txRef, tx.getStatus());
            return true;
        }

        if ("success".equalsIgnoreCase(status)) {
            tx.setStatus("SUCCESS");
            paymentRepository.save(tx);

            if (tx.getAppointment() != null) {
                Appointment appt = tx.getAppointment();
                boolean isDeposit = appt.getDepositEtb() != null
                        && appt.getDepositEtb().compareTo(BigDecimal.ZERO) > 0
                        && tx.getAmountEtb().compareTo(appt.getDepositEtb()) == 0;

                if (isDeposit) {
                    appt.setDepositPaid(true);
                    appt.setStatus("BOOKED");
                    appt.setHoldExpiresAt(null);
                    auditService.record("DEPOSIT_PAID", "Appointment", appt.getId(),
                            "PENDING_PAYMENT", "BOOKED via Chapa deposit");
                } else if ("PENDING_PAYMENT".equals(appt.getStatus())) {
                    appt.setStatus("BOOKED");
                    appt.setHoldExpiresAt(null);
                    auditService.record("APPOINTMENT_CONFIRMED", "Appointment", appt.getId(),
                            "PENDING_PAYMENT", "BOOKED via Chapa webhook");
                }
                appointmentRepository.save(appt);
                log.info("Appointment {} payment confirmed via verified Chapa webhook", appt.getId());
            }
            businessMetrics.recordPaymentSucceeded();
            return true;
        }

        tx.setStatus("FAILED");
        paymentRepository.save(tx);
        auditService.record("PAYMENT_FAILED", "PaymentTransaction", tx.getId(), status, "FAILED");
        businessMetrics.recordPaymentFailed();

        // Deposit failure releases the held slot so another customer can book.
        if (tx.getAppointment() != null
                && "PENDING_PAYMENT".equals(tx.getAppointment().getStatus())) {
            Appointment appt = tx.getAppointment();
            appt.setStatus("CANCELLED");
            appt.setHoldExpiresAt(null);
            appointmentRepository.save(appt);
            auditService.record("DEPOSIT_FAILED_SLOT_RELEASED", "Appointment", appt.getId(),
                    "PENDING_PAYMENT", "CANCELLED");
            log.info("Released appointment {} after failed deposit payment", appt.getId());
        }
        return false;
    }

    @Data
    @Builder
    public static class PaymentTransactionSummary {
        private UUID id;
        private String txRef;
        private String provider;
        private BigDecimal amountEtb;
        private String status;
        private UUID appointmentId;
        private String createdAt;
    }

    @Transactional(readOnly = true)
    public List<PaymentTransactionSummary> listRecentTransactions() {
        return paymentRepository.findTop50ByOrderByCreatedAtDesc().stream()
                .map(tx -> PaymentTransactionSummary.builder()
                        .id(tx.getId())
                        .txRef(tx.getTxRef())
                        .provider(tx.getProvider())
                        .amountEtb(tx.getAmountEtb())
                        .status(tx.getStatus())
                        .appointmentId(tx.getAppointment() != null ? tx.getAppointment().getId() : null)
                        .createdAt(tx.getCreatedAt() != null ? tx.getCreatedAt().toString() : null)
                        .build())
                .toList();
    }

    @Transactional
    public PaymentTransaction refundPayment(UUID transactionId, AuthenticatedUser authUser) {
        return refundPayment(transactionId, authUser, null);
    }

    @Transactional
    public PaymentTransaction refundPayment(UUID transactionId, AuthenticatedUser authUser, String reason) {
        PaymentTransaction tx = paymentRepository.findById(transactionId)
                .orElseThrow(() -> new IllegalArgumentException("Payment transaction not found"));

        if (tx.getAppointment() != null) {
            tenantAccessService.requireAppointmentAccess(authUser, tx.getAppointment().getId());
        }

        if (!"SUCCESS".equals(tx.getStatus())) {
            throw new IllegalStateException("Only successful payments can be refunded");
        }

        tx.setStatus("REFUNDED");
        paymentRepository.save(tx);
        String newValues = (reason != null && !reason.isBlank()) ? "REFUNDED (reason: " + reason + ")" : "REFUNDED";
        auditService.record("PAYMENT_REFUNDED", "PaymentTransaction", tx.getId(), "SUCCESS", newValues);
        log.info("Refunded payment transaction {}{}", transactionId, reason != null ? " — " + reason : "");
        return tx;
    }

    @Transactional
    public void linkPaymentToPosOrder(UUID transactionId, UUID posOrderId, AuthenticatedUser authUser) {
        PaymentTransaction tx = paymentRepository.findById(transactionId)
                .orElseThrow(() -> new IllegalArgumentException("Payment transaction not found"));
        PosOrder order = posOrderRepository.findById(posOrderId)
                .orElseThrow(() -> new IllegalArgumentException("POS order not found"));

        tenantAccessService.requireBranchAccess(authUser, order.getBranch().getId());

        tx.setPosOrder(order);
        paymentRepository.save(tx);
        auditService.record("PAYMENT_LINKED_POS", "PaymentTransaction", tx.getId(),
                null, posOrderId.toString());
    }
}
