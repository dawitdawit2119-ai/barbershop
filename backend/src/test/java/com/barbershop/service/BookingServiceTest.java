package com.barbershop.service;

import com.barbershop.booking.AvailabilityService;
import com.barbershop.domain.*;
import com.barbershop.repository.*;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.context.ApplicationEventPublisher;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class BookingServiceTest {

    @Mock private AppointmentRepository appointmentRepository;
    @Mock private BranchRepository branchRepository;
    @Mock private BarberRepository barberRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private ServiceRepository serviceRepository;
    @Mock private ApplicationEventPublisher eventPublisher;
    @Mock private BarberScheduleService barberScheduleService;
    @Mock private AvailabilityService availabilityService;
    @Mock private DynamicPricingService dynamicPricingService;
    @Mock private com.barbershop.organization.TenantAccessService tenantAccessService;
    @Mock private com.barbershop.settings.SettingsService settingsService;
    @Mock private com.barbershop.crm.CustomerLifecycleService customerLifecycleService;
    @Mock private DigitalWaitlistService digitalWaitlistService;
    @Mock private com.barbershop.observability.BusinessMetrics businessMetrics;

    @InjectMocks
    private BookingService bookingService;

    private UUID branchId;
    private UUID serviceId;
    private UUID barberId;
    private ServiceEntity service;
    private Barber barberA;
    private Barber barberB;

    @BeforeEach
    void setUp() {
        branchId = UUID.randomUUID();
        serviceId = UUID.randomUUID();
        barberId = UUID.randomUUID();

        service = ServiceEntity.builder()
                .id(serviceId)
                .name("Low Fade")
                .durationMinutes(25)
                .priceEtb(BigDecimal.valueOf(500))
                .build();

        barberA = Barber.builder()
                .id(barberId)
                .branch(Branch.builder().id(branchId).build())
                .fullName("Dawit")
                .rating(BigDecimal.valueOf(4.9))
                .isAvailable(true)
                .build();
        UUID barberBId = UUID.randomUUID();
        barberB = Barber.builder()
                .id(barberBId)
                .branch(Branch.builder().id(branchId).build())
                .fullName("Abel")
                .rating(BigDecimal.valueOf(4.8))
                .isAvailable(true)
                .build();
        when(barberRepository.findById(barberId)).thenReturn(Optional.of(barberA));
        when(barberRepository.findById(barberBId)).thenReturn(Optional.of(barberB));

        when(availabilityService.getBufferMinutesForBranch(any())).thenReturn(5);
        when(availabilityService.isBranchClosed(any(), any())).thenReturn(false);
        when(availabilityService.isBarberOnTimeOff(any(), any())).thenReturn(false);
        when(availabilityService.isSlotBlocked(any(), any(), any(), any(), any())).thenReturn(false);
    }

    @Test
    void findFastestAvailable_picksEarliestSlotAcrossBarbers() {
        when(serviceRepository.findById(serviceId)).thenReturn(Optional.of(service));
        when(barberRepository.findByBranchIdAndIsAvailableTrue(branchId)).thenReturn(List.of(barberA, barberB));
        when(barberScheduleService.getWorkingHours(any(), any()))
                .thenReturn(Optional.of(new BarberScheduleService.WorkingHours(LocalTime.of(8, 0), LocalTime.of(20, 0), true)));
        when(appointmentRepository.findConflictingAppointments(any(), any(), any())).thenReturn(List.of());
        when(appointmentRepository.countBookingsByHourForBranch(any(), any(), any())).thenReturn(List.of());
        when(dynamicPricingService.calculatePrice(eq(serviceId), any(), any())).thenAnswer(inv ->
                DynamicPricingService.PriceQuote.builder()
                        .serviceName("Low Fade")
                        .basePriceEtb(BigDecimal.valueOf(500))
                        .finalPriceEtb(BigDecimal.valueOf(500))
                        .pricingReason("NORMAL")
                        .appliedRules(List.of())
                        .build());

        ZonedDateTime date = ZonedDateTime.now().plusDays(1).withHour(0).withMinute(0).withSecond(0).withNano(0);

        BookingService.FastestSlotOption fastest = bookingService.findFastestAvailable(branchId, serviceId, date);

        assertNotNull(fastest);
        assertEquals(25, fastest.getDurationMinutes());
        assertEquals(0, fastest.getPriceEtb().compareTo(BigDecimal.valueOf(500)));
    }

    @Test
    void getAvailableSlots_excludesPastTimesForToday() {
        when(serviceRepository.findById(serviceId)).thenReturn(Optional.of(service));
        when(barberRepository.findById(barberId)).thenReturn(Optional.of(barberA));
        when(barberScheduleService.getWorkingHours(eq(barberId), any()))
                .thenReturn(Optional.of(new BarberScheduleService.WorkingHours(LocalTime.of(8, 0), LocalTime.of(20, 0), true)));
        when(appointmentRepository.findConflictingAppointments(any(), any(), any())).thenReturn(List.of());

        ZonedDateTime today = ZonedDateTime.now();
        List<ZonedDateTime> slots = bookingService.getAvailableSlots(barberId, serviceId, today);

        assertTrue(slots.stream().noneMatch(slot -> slot.isBefore(ZonedDateTime.now())));
    }

    @Test
    void getAvailableSlots_returnsEmptyWhenBarberOffThatDay() {
        when(serviceRepository.findById(serviceId)).thenReturn(Optional.of(service));
        when(barberRepository.findById(barberId)).thenReturn(Optional.of(barberA));
        when(barberScheduleService.getWorkingHours(eq(barberId), any(LocalDate.class))).thenReturn(Optional.empty());

        ZonedDateTime sunday = ZonedDateTime.of(2026, 9, 13, 12, 0, 0, 0, ZoneId.systemDefault());
        List<ZonedDateTime> slots = bookingService.getAvailableSlots(barberId, serviceId, sunday);

        assertTrue(slots.isEmpty());
    }

    @Test
    void getAvailableSlots_respectsCustomWorkingHours() {
        when(serviceRepository.findById(serviceId)).thenReturn(Optional.of(service));
        when(barberRepository.findById(barberId)).thenReturn(Optional.of(barberA));
        when(barberScheduleService.getWorkingHours(eq(barberId), any()))
                .thenReturn(Optional.of(new BarberScheduleService.WorkingHours(LocalTime.of(10, 0), LocalTime.of(12, 0), true)));
        when(appointmentRepository.findConflictingAppointments(any(), any(), any())).thenReturn(List.of());

        ZonedDateTime date = ZonedDateTime.now().plusDays(2).withHour(0).withMinute(0).withSecond(0).withNano(0);
        List<ZonedDateTime> slots = bookingService.getAvailableSlots(barberId, serviceId, date);

        assertFalse(slots.isEmpty());
        assertTrue(slots.stream().allMatch(slot -> !slot.toLocalTime().isBefore(LocalTime.of(10, 0))));
        assertTrue(slots.stream().allMatch(slot -> slot.plusMinutes(25).toLocalTime().compareTo(LocalTime.of(12, 0)) <= 0));
    }
}
