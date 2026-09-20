package com.barbershop.payment;

import com.barbershop.audit.AuditLogRepository;
import com.barbershop.domain.Appointment;
import com.barbershop.repository.AppointmentRepository;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class LeulPaymentVerifierServiceTest {

    @Mock
    private ManualPaymentSubmissionRepository manualPaymentRepository;

    @Mock
    private AppointmentRepository appointmentRepository;

    @Mock
    private AuditLogRepository auditLogRepository;

    @InjectMocks
    private LeulPaymentVerifierService verifierService;

    private UUID submissionId;
    private Appointment appointment;
    private ManualPaymentSubmission submission;

    @BeforeEach
    void setUp() {
        submissionId = UUID.randomUUID();
        appointment = Appointment.builder().status("PENDING_VERIFICATION").build();
        submission = ManualPaymentSubmission.builder()
                .id(submissionId)
                .appointment(appointment)
                .transactionReference("TX-998877")
                .amountEtb(BigDecimal.valueOf(500.00))
                .status("SUBMITTED")
                .build();
    }

    @Test
    void testLeulVerifierApprovalConfirmsAppointment() {
        when(manualPaymentRepository.findById(submissionId)).thenReturn(Optional.of(submission));
        when(manualPaymentRepository.save(any())).thenReturn(submission);

        ManualPaymentSubmission verified = verifierService.verifyPaymentByLeulVerifier(
                submissionId, null, true, "Verified against Telebirr SMS log");

        assertEquals("VERIFIED", verified.getStatus());
        assertEquals("BOOKED", appointment.getStatus());
    }

    @Test
    void testVerifyPaymentByTxRef() {
        when(manualPaymentRepository.findByTransactionReference("TX-998877")).thenReturn(Optional.of(submission));
        when(manualPaymentRepository.findById(submissionId)).thenReturn(Optional.of(submission));
        when(manualPaymentRepository.save(any())).thenReturn(submission);

        ManualPaymentSubmission verified = verifierService.verifyPaymentByTxRef(
                "TX-998877", null, true, "Verified by QR code scan");

        assertEquals("VERIFIED", verified.getStatus());
        assertEquals("BOOKED", appointment.getStatus());
    }
}
