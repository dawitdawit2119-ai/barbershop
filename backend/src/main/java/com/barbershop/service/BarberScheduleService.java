package com.barbershop.service;

import com.barbershop.domain.BarberSchedule;
import com.barbershop.repository.BarberScheduleRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.Optional;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class BarberScheduleService {

    private static final LocalTime DEFAULT_OPEN = LocalTime.of(8, 0);
    private static final LocalTime DEFAULT_CLOSE = LocalTime.of(20, 0);

    private final BarberScheduleRepository barberScheduleRepository;

    public record WorkingHours(LocalTime startTime, LocalTime endTime, boolean fromSchedule) {}

    @Transactional(readOnly = true)
    public Optional<WorkingHours> getWorkingHours(UUID barberId, LocalDate date) {
        int dayOfWeek = date.getDayOfWeek().getValue();

        Optional<BarberSchedule> schedule = barberScheduleRepository.findByBarberIdAndDayOfWeek(barberId, dayOfWeek);

        if (schedule.isEmpty()) {
            return Optional.of(new WorkingHours(DEFAULT_OPEN, DEFAULT_CLOSE, false));
        }

        BarberSchedule entry = schedule.get();
        if (!Boolean.TRUE.equals(entry.getIsActive())) {
            return Optional.empty();
        }

        return Optional.of(new WorkingHours(entry.getStartTime(), entry.getEndTime(), true));
    }

    @Transactional(readOnly = true)
    public void validateSlotWithinWorkingHours(UUID barberId, LocalDate date, LocalTime slotStart, LocalTime slotEnd) {
        WorkingHours hours = getWorkingHours(barberId, date)
                .orElseThrow(() -> new IllegalStateException("Barber is not working on this day"));

        if (slotStart.isBefore(hours.startTime()) || slotEnd.isAfter(hours.endTime())) {
            throw new IllegalStateException("Selected time is outside barber working hours ("
                    + hours.startTime() + " - " + hours.endTime() + ")");
        }
    }
}
