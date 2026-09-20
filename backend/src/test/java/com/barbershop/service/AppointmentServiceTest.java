package com.barbershop.service;

import com.barbershop.booking.AvailabilityService;
import com.barbershop.crm.CustomerLifecycleService;
import com.barbershop.domain.*;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.review.ReviewRepository;
import com.barbershop.settings.SettingsService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.ZonedDateTime;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AppointmentServiceTest {

    @Mock private AppointmentRepository appointmentRepository;
    @Mock private ReviewRepository reviewRepository;
    @Mock private CustomerLifecycleService customerLifecycleService;
    @Mock private AvailabilityService availabilityService;
    @Mock private BarberRepository barberRepository;
    @Mock private ServiceRepository serviceRepository;
    @Mock private DigitalWaitlistService digitalWaitlistService;
    @Mock private SettingsService settingsService;
    @Mock private DynamicPricingService dynamicPricingService;

    @InjectMocks
    private AppointmentService appointmentService;

    @Test
    void updateStatus_advancesBookedToArrived() {
        UUID appointmentId = UUID.randomUUID();
        Appointment appointment = buildAppointment(appointmentId, "BOOKED");

        when(appointmentRepository.findById(appointmentId)).thenReturn(Optional.of(appointment));
        when(appointmentRepository.save(any(Appointment.class))).thenAnswer(inv -> inv.getArgument(0));

        AppointmentService.AppointmentSummary result = appointmentService.updateStatus(appointmentId, "ARRIVED");

        assertEquals("ARRIVED", result.getStatus());
    }

    @Test
    void updateStatus_cancelledRecordsLifecycleEvent() {
        UUID appointmentId = UUID.randomUUID();
        Appointment appointment = buildAppointment(appointmentId, "BOOKED");

        when(appointmentRepository.findById(appointmentId)).thenReturn(Optional.of(appointment));
        when(appointmentRepository.save(any(Appointment.class))).thenAnswer(inv -> inv.getArgument(0));

        appointmentService.updateStatus(appointmentId, "CANCELLED");

        verify(customerLifecycleService).recordCancellation(appointment.getCustomer().getId());
        verify(digitalWaitlistService).notifyWaitlistForCancelledSlot(any(Appointment.class));
    }

    @Test
    void updateStatus_rejectsInvalidTransition() {
        UUID appointmentId = UUID.randomUUID();
        Appointment appointment = buildAppointment(appointmentId, "COMPLETED");

        when(appointmentRepository.findById(appointmentId)).thenReturn(Optional.of(appointment));

        assertThrows(IllegalStateException.class, () -> appointmentService.updateStatus(appointmentId, "ARRIVED"));
    }

    private Appointment buildAppointment(UUID id, String status) {
        Organization org = Organization.builder()
                .id(UUID.randomUUID())
                .name("Kemekem")
                .build();
        Branch branch = Branch.builder()
                .id(UUID.randomUUID())
                .name("Bole")
                .organization(org)
                .build();
        Customer customer = Customer.builder()
                .id(UUID.randomUUID())
                .fullName("Samuel Abera")
                .phone("+251911223344")
                .build();
        ServiceEntity service = ServiceEntity.builder()
                .id(UUID.randomUUID())
                .name("Low Fade Haircut")
                .durationMinutes(25)
                .build();
        Barber barber = Barber.builder()
                .id(UUID.randomUUID())
                .fullName("Dawit Kebede")
                .build();

        return Appointment.builder()
                .id(id)
                .branch(branch)
                .customer(customer)
                .barber(barber)
                .service(service)
                .startTime(ZonedDateTime.now().plusHours(1))
                .endTime(ZonedDateTime.now().plusHours(1).plusMinutes(25))
                .status(status)
                .notes("#1 sides")
                .build();
    }
}
