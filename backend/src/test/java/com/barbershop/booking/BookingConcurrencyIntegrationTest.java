package com.barbershop.booking;

import com.barbershop.domain.Customer;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.service.BookingService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.math.BigDecimal;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest(properties = {
        "spring.autoconfigure.exclude=org.springframework.boot.autoconfigure.data.redis.RedisAutoConfiguration"
})
@Testcontainers(disabledWithoutDocker = true)
class BookingConcurrencyIntegrationTest {

    private static final UUID BRANCH_ID = UUID.fromString("22222222-2222-2222-2222-222222222222");
    private static final UUID BARBER_ID = UUID.fromString("44444444-4444-4444-4444-111111111111");
    private static final UUID SERVICE_ID = UUID.fromString("33333333-3333-3333-3333-111111111111");
    private static final ZoneId ZONE = ZoneId.of("Africa/Addis_Ababa");

    @Container
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("barbershop_booking_test")
            .withUsername("test")
            .withPassword("test");

    @DynamicPropertySource
    static void configureProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", postgres::getJdbcUrl);
        registry.add("spring.datasource.username", postgres::getUsername);
        registry.add("spring.datasource.password", postgres::getPassword);
        registry.add("spring.data.redis.host", () -> "localhost");
        registry.add("spring.data.redis.port", () -> "6379");
    }

    @Autowired
    private BookingService bookingService;

    @Autowired
    private CustomerRepository customerRepository;

    @Autowired
    private BarberRepository barberRepository;

    @Autowired
    private ServiceRepository serviceRepository;

    @Autowired
    private AppointmentRepository appointmentRepository;

    @Autowired
    private BookingDisruptionService bookingDisruptionService;

    @ParameterizedTest
    @ValueSource(ints = {10, 50, 100})
    void onlyOneBookingWinsUnderConcurrentLoad(int threads) throws InterruptedException {
        Customer customer = newCustomer("Concurrent-" + threads);
        ZonedDateTime slot = uniqueFutureSlot(10 + threads);

        ExecutorService executor = Executors.newFixedThreadPool(Math.min(threads, 32));
        CountDownLatch startGate = new CountDownLatch(1);
        CountDownLatch done = new CountDownLatch(threads);
        AtomicInteger successes = new AtomicInteger();
        AtomicInteger failures = new AtomicInteger();

        for (int i = 0; i < threads; i++) {
            executor.submit(() -> {
                try {
                    startGate.await();
                    bookingService.createAppointment(BRANCH_ID, BARBER_ID, customer.getId(), SERVICE_ID, slot);
                    successes.incrementAndGet();
                } catch (Exception ex) {
                    failures.incrementAndGet();
                } finally {
                    done.countDown();
                }
            });
        }

        startGate.countDown();
        assertTrue(done.await(180, TimeUnit.SECONDS), "Concurrent booking burst timed out");
        executor.shutdown();

        assertEquals(1, successes.get(), "Exactly one booking should succeed for " + threads + " concurrent requests");
        assertEquals(threads - 1, failures.get(), "All other attempts should fail");
        assertEquals(1, appointmentRepository.findConflictingAppointments(
                BARBER_ID, slot.minusMinutes(1), slot.plusHours(2)).size());
    }

    @Test
    void unavailableBarberRejectedAfterSlotSelection() {
        Customer customer = newCustomer("Unavailable Barber");
        ZonedDateTime slot = uniqueFutureSlot(3);
        var barber = barberRepository.findById(BARBER_ID).orElseThrow();
        Boolean previous = barber.getIsAvailable();
        barber.setIsAvailable(false);
        barberRepository.save(barber);
        try {
            IllegalStateException ex = assertThrows(IllegalStateException.class, () ->
                    bookingService.createAppointment(BRANCH_ID, BARBER_ID, customer.getId(), SERVICE_ID, slot));
            assertTrue(ex.getMessage().toLowerCase().contains("unavailable"));
        } finally {
            barber.setIsAvailable(previous);
            barberRepository.save(barber);
        }
    }

    @Test
    void priceDriftAfterQuoteIsRejected() {
        Customer customer = newCustomer("Price Drift");
        ZonedDateTime slot = uniqueFutureSlot(5);
        IllegalStateException ex = assertThrows(IllegalStateException.class, () ->
                bookingService.createAppointment(
                        BRANCH_ID, BARBER_ID, customer.getId(), SERVICE_ID, slot, null,
                        new BigDecimal("1.00")));
        assertTrue(ex.getMessage().contains("Price changed"));
    }

    @Test
    void longerServiceDurationConflictIsBlocked() {
        Customer first = newCustomer("Duration First");
        Customer second = newCustomer("Duration Second");
        ZonedDateTime slot = uniqueFutureSlot(7);

        var firstBooking = bookingService.createAppointment(
                BRANCH_ID, BARBER_ID, first.getId(), SERVICE_ID, slot);
        // Frozen end time on the first booking must not move when catalog duration changes.
        var frozenEnd = appointmentRepository.findById(firstBooking.getAppointmentId())
                .orElseThrow().getEndTime();

        var service = serviceRepository.findById(SERVICE_ID).orElseThrow();
        int previousDuration = service.getDurationMinutes();
        service.setDurationMinutes(90);
        serviceRepository.save(service);
        try {
            assertEquals(frozenEnd,
                    appointmentRepository.findById(firstBooking.getAppointmentId()).orElseThrow().getEndTime());

            // 14:15 + 90m overlaps the first appointment's frozen window.
            ZonedDateTime overlapping = slot.plusMinutes(15);
            assertThrows(IllegalStateException.class, () ->
                    bookingService.createAppointment(BRANCH_ID, BARBER_ID, second.getId(), SERVICE_ID, overlapping));
        } finally {
            service.setDurationMinutes(previousDuration);
            serviceRepository.save(service);
        }
    }

    @Test
    void branchClosureCancelsFutureBookings() {
        Customer customer = newCustomer("Branch Close");
        ZonedDateTime slot = uniqueFutureSlot(9);
        var confirmation = bookingService.createAppointment(
                BRANCH_ID, BARBER_ID, customer.getId(), SERVICE_ID, slot);
        int cancelled = bookingDisruptionService.cancelBranchDay(
                BRANCH_ID, slot.toLocalDate(), "BRANCH_CLOSED:test");
        assertTrue(cancelled >= 1);
        assertEquals("CANCELLED",
                appointmentRepository.findById(confirmation.getAppointmentId()).orElseThrow().getStatus());
    }

    @Test
    void unpaidDepositHoldExpiresAndReleasesSlot() {
        Customer customer = newCustomer("Hold Expiry");
        ZonedDateTime slot = uniqueFutureSlot(11);
        var confirmation = bookingService.createAppointment(
                BRANCH_ID, BARBER_ID, customer.getId(), SERVICE_ID, slot);
        var appointment = appointmentRepository.findById(confirmation.getAppointmentId()).orElseThrow();
        if (!"PENDING_PAYMENT".equals(appointment.getStatus())) {
            appointment.setStatus("PENDING_PAYMENT");
            appointment.setDepositEtb(new BigDecimal("50.00"));
        }
        appointment.setHoldExpiresAt(ZonedDateTime.now().minusMinutes(1));
        appointmentRepository.save(appointment);

        int expired = bookingService.expireUnpaidDepositHolds();
        assertTrue(expired >= 1);
        assertEquals("CANCELLED",
                appointmentRepository.findById(confirmation.getAppointmentId()).orElseThrow().getStatus());

        // Slot is free again for another customer.
        Customer other = newCustomer("After Expiry");
        var rebooked = bookingService.createAppointment(
                BRANCH_ID, BARBER_ID, other.getId(), SERVICE_ID, slot);
        assertTrue(rebooked.getAppointmentId() != null);
    }

    private Customer newCustomer(String name) {
        return customerRepository.save(Customer.builder()
                .fullName(name)
                .phone("+2519" + String.format("%08d", Math.abs(System.nanoTime() % 100_000_000L)))
                .totalVisits(0)
                .build());
    }

    private ZonedDateTime uniqueFutureSlot(int dayOffset) {
        ZonedDateTime slot = ZonedDateTime.now(ZONE)
                .plusDays(dayOffset)
                .withHour(14)
                .withMinute(0)
                .withSecond(0)
                .withNano(0);
        return nextWeekdayAt(slot);
    }

    private ZonedDateTime nextWeekdayAt(ZonedDateTime candidate) {
        ZonedDateTime slot = candidate;
        while (slot.getDayOfWeek() == DayOfWeek.SUNDAY) {
            slot = slot.plusDays(1);
        }
        // Avoid colliding with seeded demo appointments on the same day/hour across tests.
        LocalDate date = slot.toLocalDate();
        int minuteBucket = (int) (System.nanoTime() % 3) * 15;
        return date.atTime(14, minuteBucket).atZone(ZONE);
    }
}
