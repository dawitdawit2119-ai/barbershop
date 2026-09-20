package com.barbershop.booking;

import com.barbershop.service.BarberScheduleService;
import com.barbershop.settings.SettingsService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AvailabilityService {

    private final BarberScheduleService barberScheduleService;
    private final BranchHolidayRepository branchHolidayRepository;
    private final BarberScheduleBreakRepository breakRepository;
    private final BarberTimeOffRepository timeOffRepository;
    private final SettingsService settingsService;

    @Value("${booking.buffer-minutes:5}")
    private int defaultBufferMinutes;

    public int getBufferMinutes() {
        return defaultBufferMinutes;
    }

    public int getBufferMinutesForBranch(UUID branchId) {
        try {
            return settingsService.getBookingBufferMinutesForBranch(branchId);
        } catch (Exception ex) {
            return defaultBufferMinutes;
        }
    }

    @Transactional(readOnly = true)
    public boolean isBranchClosed(UUID branchId, LocalDate date) {
        return branchHolidayRepository.findByBranchIdAndHolidayDate(branchId, date).isPresent();
    }

    @Transactional(readOnly = true)
    public boolean isBarberOnTimeOff(UUID barberId, LocalDate date) {
        return timeOffRepository.findActiveOnDate(barberId, date).isPresent();
    }

    @Transactional(readOnly = true)
    public void validateBookableSlot(UUID branchId, UUID barberId, LocalDate date,
                                       LocalTime slotStart, LocalTime slotEnd) {
        if (isBranchClosed(branchId, date)) {
            throw new IllegalStateException("Branch is closed on this date");
        }
        if (isBarberOnTimeOff(barberId, date)) {
            throw new IllegalStateException("Barber is on leave for this date");
        }

        barberScheduleService.validateSlotWithinWorkingHours(barberId, date, slotStart, slotEnd);

        int dayOfWeek = date.getDayOfWeek().getValue();
        for (BarberScheduleBreak breakPeriod : breakRepository.findByBarberIdAndDayOfWeek(barberId, dayOfWeek)) {
            if (timesOverlap(slotStart, slotEnd, breakPeriod.getStartTime(), breakPeriod.getEndTime())) {
                throw new IllegalStateException("Selected time overlaps a barber break ("
                        + breakPeriod.getStartTime() + " - " + breakPeriod.getEndTime() + ")");
            }
        }
    }

    @Transactional(readOnly = true)
    public boolean isSlotBlocked(UUID branchId, UUID barberId, LocalDate date,
                                 LocalTime slotStart, LocalTime slotEnd) {
        if (isBranchClosed(branchId, date) || isBarberOnTimeOff(barberId, date)) {
            return true;
        }
        if (barberScheduleService.getWorkingHours(barberId, date).isEmpty()) {
            return true;
        }

        int dayOfWeek = date.getDayOfWeek().getValue();
        for (BarberScheduleBreak breakPeriod : breakRepository.findByBarberIdAndDayOfWeek(barberId, dayOfWeek)) {
            if (timesOverlap(slotStart, slotEnd, breakPeriod.getStartTime(), breakPeriod.getEndTime())) {
                return true;
            }
        }
        return false;
    }

    private boolean timesOverlap(LocalTime aStart, LocalTime aEnd, LocalTime bStart, LocalTime bEnd) {
        return aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
    }
}
