package com.barbershop.booking;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.BarberScheduleException;

import com.barbershop.domain.ServiceEntity;
import com.barbershop.domain.WalkinQueue;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BarberScheduleExceptionRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.repository.WalkinQueueRepository;
import com.barbershop.service.BarberScheduleService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.*;


@Component
@RequiredArgsConstructor
public class DynamicAvailabilityEngine {

    private final BarberRepository barberRepository;
    private final ServiceRepository serviceRepository;
    private final AppointmentRepository appointmentRepository;
    private final WalkinQueueRepository walkinQueueRepository;
    private final BarberScheduleService barberScheduleService;
    private final BarberScheduleBreakRepository breakRepository;
    private final BarberScheduleExceptionRepository exceptionRepository;
    private final AvailabilityService availabilityService;

    @Data
    @Builder
    public static class AvailableSlot {
        private UUID barberId;
        private String barberName;
        private BigDecimal barberRating;
        private ZonedDateTime startTime;
        private ZonedDateTime endTime;
        private int durationMinutes;
        private int bufferMinutes;
        private boolean isFastest;
    }

    @Data
    @Builder
    public static class TimeInterval {
        private LocalTime startTime;
        private LocalTime endTime;
    }

    @Transactional(readOnly = true)
    public List<AvailableSlot> calculateAvailability(UUID branchId, UUID requestedBarberId, UUID serviceId, ZonedDateTime dateTime) {
        ServiceEntity service = serviceRepository.findById(serviceId)
                .orElseThrow(() -> new IllegalArgumentException("Service not found"));

        LocalDate date = dateTime.toLocalDate();
        ZoneId zone = dateTime.getZone() != null ? dateTime.getZone() : ZoneId.systemDefault();

        if (availabilityService.isBranchClosed(branchId, date)) {
            return List.of();
        }

        int duration = service.getDurationMinutes();
        int buffer = service.getBufferMinutes() != null ? service.getBufferMinutes() : availabilityService.getBufferMinutesForBranch(branchId);
        int totalOccupationMinutes = duration + buffer;

        List<Barber> targetBarbers = new ArrayList<>();
        if (requestedBarberId != null) {
            Barber barber = barberRepository.findById(requestedBarberId)
                    .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
            if (Boolean.TRUE.equals(barber.getIsAvailable())) {
                targetBarbers.add(barber);
            }
        } else {
            List<Barber> branchBarbers = barberRepository.findByBranchId(branchId);
            for (Barber b : branchBarbers) {
                if (Boolean.TRUE.equals(b.getIsAvailable())) {
                    targetBarbers.add(b);
                }
            }
        }

        List<AvailableSlot> allSlots = new ArrayList<>();
        ZonedDateTime now = ZonedDateTime.now(zone);

        for (Barber barber : targetBarbers) {
            List<AvailableSlot> barberSlots = calculateBarberSlots(barber, service, date, zone, now, totalOccupationMinutes, duration, buffer);
            allSlots.addAll(barberSlots);
        }

        allSlots.sort(Comparator.comparing(AvailableSlot::getStartTime));
        if (!allSlots.isEmpty()) {
            allSlots.get(0).setFastest(true);
        }

        return allSlots;
    }

    private List<AvailableSlot> calculateBarberSlots(Barber barber, ServiceEntity service, LocalDate date, ZoneId zone, ZonedDateTime now, int totalOccupationMinutes, int duration, int buffer) {
        UUID barberId = barber.getId();

        List<BarberScheduleException> exceptions = exceptionRepository.findByBarberIdAndExceptionDate(barberId, date);
        for (BarberScheduleException ex : exceptions) {
            if (!Boolean.TRUE.equals(ex.getIsAvailable()) && ex.getStartTime() == null && ex.getEndTime() == null) {
                return List.of();
            }
        }

        int dayOfWeek = date.getDayOfWeek().getValue();
        List<TimeInterval> workingIntervals = new ArrayList<>();

        var workingHoursOpt = barberScheduleService.getWorkingHours(barberId, date);
        if (workingHoursOpt.isPresent()) {
            workingIntervals.add(new TimeInterval(workingHoursOpt.get().startTime(), workingHoursOpt.get().endTime()));
        }

        for (BarberScheduleException ex : exceptions) {
            if (Boolean.TRUE.equals(ex.getIsAvailable()) && ex.getStartTime() != null && ex.getEndTime() != null) {
                workingIntervals.add(new TimeInterval(ex.getStartTime(), ex.getEndTime()));
            }
        }

        if (workingIntervals.isEmpty()) {
            return List.of();
        }

        List<TimeInterval> breaks = new ArrayList<>();
        for (BarberScheduleBreak b : breakRepository.findByBarberIdAndDayOfWeek(barberId, dayOfWeek)) {
            breaks.add(new TimeInterval(b.getStartTime(), b.getEndTime()));
        }
        for (BarberScheduleException ex : exceptions) {
            if (!Boolean.TRUE.equals(ex.getIsAvailable()) && ex.getStartTime() != null && ex.getEndTime() != null) {
                breaks.add(new TimeInterval(ex.getStartTime(), ex.getEndTime()));
            }
        }

        ZonedDateTime dayStart = date.atStartOfDay(zone);
        ZonedDateTime dayEnd = date.plusDays(1).atStartOfDay(zone);
        List<Appointment> existingAppointments = appointmentRepository.findByBarberIdAndStartTimeBetween(barberId, dayStart, dayEnd);
        List<WalkinQueue> activeQueue = walkinQueueRepository.findByBranchIdAndStatusInOrderByPriorityDescQueueNumberAsc(barber.getBranch().getId(), List.of("WAITING", "IN_SERVICE", "IN_CHAIR"));


        List<AvailableSlot> validSlots = new ArrayList<>();
        int stepMinutes = 15;

        for (TimeInterval interval : workingIntervals) {
            LocalTime cursor = interval.getStartTime();
            LocalTime maxStart = interval.getEndTime().minusMinutes(totalOccupationMinutes);

            while (!cursor.isAfter(maxStart)) {
                LocalTime slotStartLocal = cursor;
                LocalTime slotEndLocal = cursor.plusMinutes(duration);
                LocalTime occupationEndLocal = cursor.plusMinutes(totalOccupationMinutes);

                ZonedDateTime slotStart = date.atTime(slotStartLocal).atZone(zone);
                ZonedDateTime slotEnd = date.atTime(slotEndLocal).atZone(zone);
                ZonedDateTime occupationEnd = date.atTime(occupationEndLocal).atZone(zone);

                if (!slotStart.isBefore(now)) {
                    boolean isValid = true;

                    for (TimeInterval b : breaks) {
                        if (timesOverlap(slotStartLocal, occupationEndLocal, b.getStartTime(), b.getEndTime())) {
                            isValid = false;
                            break;
                        }
                    }

                    if (isValid) {
                        for (Appointment appt : existingAppointments) {
                            if ("CANCELLED".equals(appt.getStatus()) || "NO_SHOW".equals(appt.getStatus())) {
                                continue;
                            }
                            int apptBuffer = appt.getBufferMinutes() != null ? appt.getBufferMinutes() : buffer;
                            ZonedDateTime apptOccupiedStart = appt.getStartTime().minusMinutes(buffer);
                            ZonedDateTime apptOccupiedEnd = appt.getEndTime().plusMinutes(apptBuffer);

                            if (intervalsOverlap(slotStart, occupationEnd, apptOccupiedStart, apptOccupiedEnd)) {
                                isValid = false;
                                break;
                            }
                        }
                    }

                    if (isValid) {
                        validSlots.add(AvailableSlot.builder()
                                .barberId(barberId)
                                .barberName(barber.getFullName())
                                .barberRating(barber.getRating())
                                .startTime(slotStart)
                                .endTime(slotEnd)
                                .durationMinutes(duration)
                                .bufferMinutes(buffer)
                                .isFastest(false)
                                .build());
                    }
                }

                cursor = cursor.plusMinutes(stepMinutes);
            }
        }

        return validSlots;
    }

    private boolean timesOverlap(LocalTime aStart, LocalTime aEnd, LocalTime bStart, LocalTime bEnd) {
        return aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
    }

    private boolean intervalsOverlap(ZonedDateTime aStart, ZonedDateTime aEnd, ZonedDateTime bStart, ZonedDateTime bEnd) {
        return aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
    }
}
