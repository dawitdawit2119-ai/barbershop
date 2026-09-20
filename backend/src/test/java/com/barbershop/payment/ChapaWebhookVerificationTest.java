package com.barbershop.payment;

import com.barbershop.audit.AuditService;
import com.barbershop.domain.Appointment;
import com.barbershop.repository.AppointmentRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class ChapaWebhookVerificationTest {

    @Mock private PaymentTransactionRepository paymentRepository;
    @Mock private AppointmentRepository appointmentRepository;
    @Mock private ChapaSignatureVerifier signatureVerifier;
    @Mock private ChapaApiClient chapaApiClient;
    @Mock private AuditService auditService;
    @Mock private com.barbershop.organization.TenantAccessService tenantAccessService;
    @Mock private com.barbershop.repository.PosOrderRepository posOrderRepository;
    @Mock private com.barbershop.observability.BusinessMetrics businessMetrics;

    @InjectMocks
    private ChapaPaymentService chapaPaymentService;

    private String txRef;
    private PaymentTransaction transaction;
    private Appointment appointment;

    @BeforeEach
    void setUp() {
        txRef = "chapa-tx-12345";
        appointment = Appointment.builder().status("PENDING_PAYMENT").build();
        transaction = PaymentTransaction.builder()
                .txRef(txRef)
                .status("PENDING")
                .appointment(appointment)
                .build();
    }

    @Test
    void testWebhookVerificationConfirmsAppointment() {
        when(signatureVerifier.verify(txRef, "success", "signature123")).thenReturn(true);
        when(paymentRepository.findByTxRef(txRef)).thenReturn(Optional.of(transaction));
        when(paymentRepository.save(any())).thenReturn(transaction);
        when(appointmentRepository.save(any())).thenReturn(appointment);

        boolean result = chapaPaymentService.processChapaWebhook(txRef, "success", "signature123");

        assertTrue(result);
    }
}
