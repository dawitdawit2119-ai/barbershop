package com.barbershop.service;

import com.barbershop.domain.BarberSchedule;
import com.barbershop.repository.BarberScheduleRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class BarberScheduleServiceTest {

    @Mock
    private BarberScheduleRepository barberScheduleRepository;

    @InjectMocks
    private BarberScheduleService barberScheduleService;

    @Test
    void getWorkingHours_returnsEmptyWhenDayInactive() {
        UUID barberId = UUID.randomUUID();
        LocalDate monday = LocalDate.of(2026, 9, 14);

        when(barberScheduleRepository.findByBarberIdAndDayOfWeek(barberId, 1))
                .thenReturn(Optional.of(BarberSchedule.builder()
                        .dayOfWeek(1)
                        .startTime(LocalTime.of(8, 0))
                        .endTime(LocalTime.of(20, 0))
                        .isActive(false)
                        .build()));

        assertTrue(barberScheduleService.getWorkingHours(barberId, monday).isEmpty());
    }

    @Test
    void getWorkingHours_usesCustomHoursWhenScheduled() {
        UUID barberId = UUID.randomUUID();
        LocalDate tuesday = LocalDate.of(2026, 9, 15);

        when(barberScheduleRepository.findByBarberIdAndDayOfWeek(barberId, 2))
                .thenReturn(Optional.of(BarberSchedule.builder()
                        .dayOfWeek(2)
                        .startTime(LocalTime.of(10, 0))
                        .endTime(LocalTime.of(16, 0))
                        .isActive(true)
                        .build()));

        BarberScheduleService.WorkingHours hours = barberScheduleService.getWorkingHours(barberId, tuesday).orElseThrow();

        assertEquals(LocalTime.of(10, 0), hours.startTime());
        assertEquals(LocalTime.of(16, 0), hours.endTime());
    }
}
