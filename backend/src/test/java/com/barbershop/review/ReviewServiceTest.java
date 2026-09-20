package com.barbershop.review;

import com.barbershop.audit.AuditService;
import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.Customer;
import com.barbershop.domain.Organization;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.settings.SettingsService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;

import java.time.ZonedDateTime;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class ReviewServiceTest {

    @Mock private AppointmentRepository appointmentRepository;
    @Mock private ReviewRepository reviewRepository;
    @Mock private BarberRepository barberRepository;
    @Mock private SettingsService settingsService;
    @Mock private TenantAccessService tenantAccessService;
    @Mock private AuditService auditService;

    @InjectMocks
    private ReviewService reviewService;

    private UUID appointmentId;
    private UUID customerId;
    private AuthenticatedUser customerUser;
    private AuthenticatedUser barberUser;

    @BeforeEach
    void setUp() {
        appointmentId = UUID.randomUUID();
        customerId = UUID.randomUUID();
        customerUser = new AuthenticatedUser(
                UUID.randomUUID(), "sam@customer.et", "CUSTOMER", null, null, customerId, true);
        barberUser = new AuthenticatedUser(
                UUID.randomUUID(), "barber@shop.et", "BARBER", UUID.randomUUID(), UUID.randomUUID(), null, true);
    }

    @Test
    void nonCompletedAppointmentReviewDenied() {
        Appointment uncompleted = Appointment.builder()
                .status("BOOKED")
                .customer(Customer.builder().id(customerId).build())
                .endTime(ZonedDateTime.now())
                .build();
        when(appointmentRepository.findById(appointmentId)).thenReturn(Optional.of(uncompleted));

        assertThrows(IllegalStateException.class, () ->
                reviewService.submitVerifiedReview(customerUser, appointmentId, 5, 5, 5, "Great cut!"));
    }

    @Test
    void duplicateReviewDenied() {
        Appointment completed = completedAppointment();
        when(appointmentRepository.findById(appointmentId)).thenReturn(Optional.of(completed));
        when(reviewRepository.existsByAppointment_Id(appointmentId)).thenReturn(true);

        assertThrows(IllegalStateException.class, () ->
                reviewService.submitVerifiedReview(customerUser, appointmentId, 5, 5, 5, "Great cut!"));
    }

    @Test
    void barberCannotSubmitCustomerReview() {
        assertThrows(AccessDeniedException.class, () ->
                reviewService.submitVerifiedReview(barberUser, appointmentId, 5, 5, 5, "Fake review"));
    }

    @Test
    void otherCustomerCannotReviewAppointment() {
        Appointment completed = completedAppointment();
        when(appointmentRepository.findById(appointmentId)).thenReturn(Optional.of(completed));

        AuthenticatedUser other = new AuthenticatedUser(
                UUID.randomUUID(), "other@customer.et", "CUSTOMER", null, null, UUID.randomUUID(), true);

        assertThrows(AccessDeniedException.class, () ->
                reviewService.submitVerifiedReview(other, appointmentId, 5, 5, 5, "Not mine"));
    }

    @Test
    void submitReview_pendingWhenAutoApproveDisabled() {
        Appointment completed = completedAppointment();
        UUID orgId = completed.getBranch().getOrganization().getId();

        when(appointmentRepository.findById(appointmentId)).thenReturn(Optional.of(completed));
        when(reviewRepository.existsByAppointment_Id(appointmentId)).thenReturn(false);
        when(settingsService.isReviewAutoApprove(orgId)).thenReturn(false);
        when(settingsService.getReviewSubmitWindowDays(orgId)).thenReturn(30);
        when(reviewRepository.saveAndFlush(any())).thenAnswer(inv -> {
            Review r = inv.getArgument(0);
            r.setId(UUID.randomUUID());
            r.setCreatedAt(ZonedDateTime.now());
            return r;
        });

        ReviewService.ReviewSummary summary = reviewService.submitVerifiedReview(
                customerUser, appointmentId, 5, 4, 5, "Great cut!");

        assertEquals("PENDING", summary.getStatus());
        verify(auditService).record(any(), any(), any(UUID.class), any(), any());
    }

    @Test
    void editOutsideWindowDenied() {
        UUID reviewId = UUID.randomUUID();
        UUID orgId = UUID.randomUUID();
        Organization org = Organization.builder().id(orgId).name("Org").build();
        Branch branch = Branch.builder().id(UUID.randomUUID()).organization(org).build();
        Barber barber = Barber.builder().id(UUID.randomUUID()).fullName("Dawit").branch(branch).build();
        Customer customer = Customer.builder().id(customerId).fullName("Sam").build();
        Appointment appointment = Appointment.builder().id(appointmentId).branch(branch).build();

        Review review = Review.builder()
                .id(reviewId)
                .appointment(appointment)
                .customer(customer)
                .barber(barber)
                .haircutRating(5)
                .cleanlinessRating(5)
                .waitTimeRating(5)
                .overallRating(java.math.BigDecimal.valueOf(5))
                .status("APPROVED")
                .createdAt(ZonedDateTime.now().minusHours(48))
                .build();

        when(reviewRepository.findById(reviewId)).thenReturn(Optional.of(review));
        when(settingsService.getReviewEditWindowHours(orgId)).thenReturn(24);

        assertThrows(IllegalStateException.class, () ->
                reviewService.editReview(customerUser, reviewId, 4, 4, 4, "Updated"));
    }

    private Appointment completedAppointment() {
        UUID orgId = UUID.randomUUID();
        Organization org = Organization.builder().id(orgId).name("Test Org").build();
        Branch branch = Branch.builder().id(UUID.randomUUID()).organization(org).build();
        Barber barber = Barber.builder().id(UUID.randomUUID()).fullName("Dawit").branch(branch).build();
        Customer customer = Customer.builder().id(customerId).fullName("Sam").build();
        return Appointment.builder()
                .id(appointmentId)
                .status("COMPLETED")
                .customer(customer)
                .barber(barber)
                .branch(branch)
                .startTime(ZonedDateTime.now().minusHours(2))
                .endTime(ZonedDateTime.now().minusHours(1))
                .build();
    }
}
