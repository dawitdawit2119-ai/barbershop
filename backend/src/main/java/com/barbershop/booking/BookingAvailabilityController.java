package com.barbershop.booking;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;


import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/admin/booking-availability")
@RequiredArgsConstructor
public class BookingAvailabilityController {

    private final TenantAccessService tenantAccessService;
    private final BranchHolidayRepository branchHolidayRepository;
    private final BarberScheduleBreakRepository breakRepository;
    private final BarberTimeOffRepository timeOffRepository;
    private final BookingDisruptionService bookingDisruptionService;

    @GetMapping("/branches/{branchId}/holidays")
    public ResponseEntity<List<BranchHoliday>> listHolidays(@PathVariable UUID branchId) {
        tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);
        return ResponseEntity.ok(branchHolidayRepository.findByBranchIdOrderByHolidayDateAsc(branchId));
    }

    @PostMapping("/branches/{branchId}/holidays")
    public ResponseEntity<BranchHoliday> addHoliday(
            @PathVariable UUID branchId,
            @Valid @RequestBody HolidayRequest request) {
        Branch branch = tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);
        BranchHoliday holiday = branchHolidayRepository.save(BranchHoliday.builder()
                .branch(branch)
                .holidayDate(request.getHolidayDate())
                .name(request.getName())
                .build());
        bookingDisruptionService.cancelBranchDay(
                branchId,
                request.getHolidayDate(),
                "BRANCH_CLOSED:" + (request.getName() != null ? request.getName() : "holiday")
        );
        return ResponseEntity.ok(holiday);
    }

    @DeleteMapping("/holidays/{holidayId}")
    @Transactional
    public ResponseEntity<Void> deleteHoliday(@PathVariable UUID holidayId) {
        BranchHoliday holiday = branchHolidayRepository.findById(holidayId)
                .orElseThrow(() -> new IllegalArgumentException("Holiday not found"));
        tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), holiday.getBranch().getId());
        branchHolidayRepository.delete(holiday);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/barbers/{barberId}/breaks")
    public ResponseEntity<BarberScheduleBreak> addBreak(
            @PathVariable UUID barberId,
            @Valid @RequestBody BreakRequest request) {
        Barber barber = tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        BarberScheduleBreak breakEntry = breakRepository.save(BarberScheduleBreak.builder()
                .barber(barber)
                .dayOfWeek(request.getDayOfWeek())
                .startTime(request.getStartTime())
                .endTime(request.getEndTime())
                .label(request.getLabel())
                .build());
        return ResponseEntity.ok(breakEntry);
    }

    @GetMapping("/barbers/{barberId}/breaks")
    public ResponseEntity<List<BarberScheduleBreak>> listBreaks(@PathVariable UUID barberId) {
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        return ResponseEntity.ok(breakRepository.findByBarber_IdOrderByDayOfWeekAscStartTimeAsc(barberId));
    }

    @DeleteMapping("/breaks/{breakId}")
    @Transactional
    public ResponseEntity<Void> deleteBreak(@PathVariable UUID breakId) {
        BarberScheduleBreak breakEntry = breakRepository.findById(breakId)
                .orElseThrow(() -> new IllegalArgumentException("Break not found"));
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), breakEntry.getBarber().getId());
        breakRepository.delete(breakEntry);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/barbers/{barberId}/time-off")
    public ResponseEntity<BarberTimeOff> addTimeOff(
            @PathVariable UUID barberId,
            @Valid @RequestBody TimeOffRequest request) {
        Barber barber = tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        BarberTimeOff timeOff = timeOffRepository.save(BarberTimeOff.builder()
                .barber(barber)
                .startDate(request.getStartDate())
                .endDate(request.getEndDate())
                .reason(request.getReason())
                .build());
        bookingDisruptionService.cancelBarberDateRange(
                barberId,
                request.getStartDate(),
                request.getEndDate(),
                "BARBER_TIME_OFF:" + (request.getReason() != null ? request.getReason() : "leave")
        );
        return ResponseEntity.ok(timeOff);
    }

    @GetMapping("/barbers/{barberId}/time-off")
    public ResponseEntity<List<BarberTimeOff>> listTimeOff(@PathVariable UUID barberId) {
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        return ResponseEntity.ok(timeOffRepository.findByBarber_IdOrderByStartDateDesc(barberId));
    }

    @DeleteMapping("/time-off/{timeOffId}")
    @Transactional
    public ResponseEntity<Void> deleteTimeOff(@PathVariable UUID timeOffId) {
        BarberTimeOff timeOff = timeOffRepository.findById(timeOffId)
                .orElseThrow(() -> new IllegalArgumentException("Time off not found"));
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), timeOff.getBarber().getId());
        timeOffRepository.delete(timeOff);
        return ResponseEntity.noContent().build();
    }


    @Data
    public static class HolidayRequest {
        @NotNull private LocalDate holidayDate;
        private String name;
    }

    @Data
    public static class BreakRequest {
        @Min(1) @Max(7) private int dayOfWeek;
        @NotNull private LocalTime startTime;
        @NotNull private LocalTime endTime;
        private String label;
    }

    @Data
    public static class TimeOffRequest {
        @NotNull private LocalDate startDate;
        @NotNull private LocalDate endDate;
        private String reason;
    }
}
