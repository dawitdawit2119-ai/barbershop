package com.barbershop.queue;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.WalkinQueue;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.settings.SettingsService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.test.util.ReflectionTestUtils;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class QueueEtaCalculatorTest {

    @Mock private AppointmentRepository appointmentRepository;
    @Mock private BarberRepository barberRepository;
    @Mock private SettingsService settingsService;

    @InjectMocks
    private QueueEtaCalculator queueEtaCalculator;

    private UUID barberId;
    private UUID branchId;

    @BeforeEach
    void setUp() {
        barberId = UUID.randomUUID();
        branchId = UUID.randomUUID();
        ReflectionTestUtils.setField(queueEtaCalculator, "defaultServiceMinutes", 25);
        ReflectionTestUtils.setField(queueEtaCalculator, "defaultBufferMinutes", 5);
        when(appointmentRepository.findByBarberIdAndStatus(any(), eq("IN_SERVICE")))
                .thenReturn(List.of());
        when(appointmentRepository.findByBarberIdAndStartTimeBetween(any(), any(), any()))
                .thenReturn(List.of());
        when(settingsService.getBookingBufferMinutesForBranch(any())).thenReturn(5);
        when(settingsService.getOrganizationIdForBranch(any())).thenReturn(UUID.randomUUID());
        when(settingsService.getAppointmentChairHoldMinutes(any())).thenReturn(0);
        when(barberRepository.findById(barberId)).thenReturn(Optional.of(
                Barber.builder().id(barberId).isAvailable(true).build()));
    }

    @Test
    void calculateWaitForNewEntry_sumsServiceDurationsAndBuffers() {
        Barber barber = Barber.builder().id(barberId).isAvailable(true).build();
        Branch branch = Branch.builder().id(branchId).build();

        WalkinQueue first = WalkinQueue.builder()
                .branch(branch)
                .barber(barber)
                .status("WAITING")
                .serviceDurationMinutes(25)
                .queueNumber(1)
                .priority(0)
                .build();
        WalkinQueue second = WalkinQueue.builder()
                .branch(branch)
                .barber(barber)
                .status("WAITING")
                .serviceDurationMinutes(15)
                .queueNumber(2)
                .priority(0)
                .build();

        int wait = queueEtaCalculator.calculateWaitForNewEntry(List.of(first, second), barberId, 25);

        // 25+5 + 15+5 = 50
        assertEquals(50, wait);
    }

    @Test
    void calculateWaitForNewEntry_includesInChairRemainingTime() {
        Barber barber = Barber.builder().id(barberId).isAvailable(true).build();
        Branch branch = Branch.builder().id(branchId).build();

        WalkinQueue inChair = WalkinQueue.builder()
                .branch(branch)
                .barber(barber)
                .status("IN_CHAIR")
                .serviceDurationMinutes(25)
                .queueNumber(1)
                .priority(0)
                .build();

        int wait = queueEtaCalculator.calculateWaitForNewEntry(List.of(inChair), barberId, 25);

        // default remaining in chair = 25/2 = 12
        assertEquals(12, wait);
    }
}
