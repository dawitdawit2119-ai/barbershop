package com.barbershop.booking;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.BarberServiceStats;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberServiceStatsRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.ZonedDateTime;
import java.util.*;

@Component
@RequiredArgsConstructor
public class DynamicEtaEngine {

    private final AppointmentRepository appointmentRepository;
    private final BarberServiceStatsRepository statsRepository;

    @Data
    @Builder
    public static class TimelineEtaDto {
        private UUID appointmentId;
        private UUID branchId;
        private String branchName;
        private UUID barberId;
        private String barberName;
        private UUID customerId;
        private String customerName;
        private String serviceName;
        private String status;

        private ZonedDateTime scheduledStart;
        private ZonedDateTime scheduledEnd;

        private ZonedDateTime actualArrival;
        private ZonedDateTime actualStart;
        private ZonedDateTime actualEnd;

        private ZonedDateTime estimatedStart;
        private ZonedDateTime estimatedEnd;

        private int durationMinutes;
        private int bufferMinutes;
        private int delayMinutes;
        private String delayStatus; // ON_TIME, RUNNING_LATE, RUNNING_EARLY, COMPLETED
        private String statusDetail;
        private int queuePositionAhead;
    }

    @Transactional(readOnly = true)
    public TimelineEtaDto calculateEtaForAppointment(UUID appointmentId) {
        Appointment appointment = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));

        return calculateTimelineForAppointment(appointment);
    }

    @Transactional(readOnly = true)
    public List<TimelineEtaDto> calculateBarberTodayTimeline(UUID barberId, ZonedDateTime date) {
        ZonedDateTime dayStart = date.toLocalDate().atStartOfDay(date.getZone());
        ZonedDateTime dayEnd = date.toLocalDate().plusDays(1).atStartOfDay(date.getZone());

        List<Appointment> dayAppts = appointmentRepository.findByBarberIdAndStartTimeBetween(barberId, dayStart, dayEnd);
        dayAppts.sort(Comparator.comparing(Appointment::getStartTime));

        List<TimelineEtaDto> timeline = new ArrayList<>();
        ZonedDateTime runningEstCursor = null;

        for (int i = 0; i < dayAppts.size(); i++) {
            Appointment appt = dayAppts.get(i);
            TimelineEtaDto dto = calculateSingleEtaInChain(appt, runningEstCursor, i);
            timeline.add(dto);
            if (!List.of("CANCELLED", "NO_SHOW").contains(appt.getStatus())) {
                runningEstCursor = dto.getEstimatedEnd().plusMinutes(dto.getBufferMinutes());
            }
        }

        return timeline;
    }

    private TimelineEtaDto calculateTimelineForAppointment(Appointment appointment) {
        if (appointment.getBarber() == null) {
            return buildStandaloneDto(appointment, appointment.getStartTime(), appointment.getEndTime(), 0, "ON_TIME", "Scheduled", 0);
        }

        ZonedDateTime dayStart = appointment.getStartTime().toLocalDate().atStartOfDay(appointment.getStartTime().getZone());
        ZonedDateTime dayEnd = appointment.getStartTime().toLocalDate().plusDays(1).atStartOfDay(appointment.getStartTime().getZone());

        List<Appointment> dayAppts = appointmentRepository.findByBarberIdAndStartTimeBetween(appointment.getBarber().getId(), dayStart, dayEnd);
        dayAppts.sort(Comparator.comparing(Appointment::getStartTime));

        TimelineEtaDto targetDto = null;
        ZonedDateTime runningEstCursor = null;

        for (int i = 0; i < dayAppts.size(); i++) {
            Appointment appt = dayAppts.get(i);
            TimelineEtaDto dto = calculateSingleEtaInChain(appt, runningEstCursor, i);
            if (appt.getId().equals(appointment.getId())) {
                targetDto = dto;
            }
            if (!List.of("CANCELLED", "NO_SHOW").contains(appt.getStatus())) {
                runningEstCursor = dto.getEstimatedEnd().plusMinutes(dto.getBufferMinutes());
            }
        }

        return targetDto != null ? targetDto : buildStandaloneDto(appointment, appointment.getStartTime(), appointment.getEndTime(), 0, "ON_TIME", "Scheduled", 0);
    }

    private TimelineEtaDto calculateSingleEtaInChain(Appointment appt, ZonedDateTime previousEstEndCursor, int queueIndex) {
        ZonedDateTime now = ZonedDateTime.now(appt.getStartTime().getZone());
        int buffer = appt.getBufferMinutes() != null ? appt.getBufferMinutes() : 5;
        int expectedDuration = appt.getDurationMinutes() != null ? appt.getDurationMinutes() : 30;

        if (appt.getBarber() != null && appt.getService() != null) {
            Optional<BarberServiceStats> stats = statsRepository.findByBarberIdAndServiceId(appt.getBarber().getId(), appt.getService().getId());
            if (stats.isPresent() && stats.get().getSampleCount() >= 5) {
                expectedDuration = stats.get().getMedianDurationMinutes();
            }
        }

        ZonedDateTime estStart;
        ZonedDateTime estEnd;
        String delayStatus;
        int delayMinutes = 0;
        String statusDetail;

        if ("COMPLETED".equals(appt.getStatus())) {
            ZonedDateTime actualSt = appt.getActualStart() != null ? appt.getActualStart() : appt.getStartTime();
            ZonedDateTime actualEd = appt.getActualEnd() != null ? appt.getActualEnd() : appt.getEndTime();
            estStart = actualSt;
            estEnd = actualEd;
            delayStatus = "COMPLETED";
            statusDetail = "Service completed";
        } else if ("IN_SERVICE".equals(appt.getStatus())) {
            ZonedDateTime actualSt = appt.getActualStart() != null ? appt.getActualStart() : now;
            estStart = actualSt;
            estEnd = actualSt.plusMinutes(expectedDuration);

            delayMinutes = (int) Duration.between(appt.getStartTime(), actualSt).toMinutes();
            if (delayMinutes > 5) {
                delayStatus = "RUNNING_LATE";
                statusDetail = "In service • Running " + delayMinutes + "m behind schedule";
            } else if (delayMinutes < -5) {
                delayStatus = "RUNNING_EARLY";
                statusDetail = "In service • Started " + Math.abs(delayMinutes) + "m early";
            } else {
                delayStatus = "ON_TIME";
                statusDetail = "In service • On schedule";
            }
        } else if ("ARRIVED".equals(appt.getStatus()) || "WAITING".equals(appt.getStatus())) {
            estStart = previousEstEndCursor != null && previousEstEndCursor.isAfter(now) ? previousEstEndCursor : now;
            estEnd = estStart.plusMinutes(expectedDuration);

            delayMinutes = (int) Duration.between(appt.getStartTime(), estStart).toMinutes();
            if (delayMinutes > 5) {
                delayStatus = "RUNNING_LATE";
                statusDetail = "Checked in • Estimated start in " + Duration.between(now, estStart).toMinutes() + "m (" + delayMinutes + "m late)";
            } else {
                delayStatus = "ON_TIME";
                statusDetail = "Checked in • Next customer up";
            }
        } else if (List.of("CANCELLED", "NO_SHOW").contains(appt.getStatus())) {
            estStart = appt.getStartTime();
            estEnd = appt.getEndTime();
            delayStatus = appt.getStatus();
            statusDetail = appt.getStatus();
        } else { // BOOKED or PENDING_PAYMENT
            if (previousEstEndCursor != null && previousEstEndCursor.isAfter(appt.getStartTime())) {
                estStart = previousEstEndCursor;
            } else {
                estStart = appt.getStartTime();
            }
            estEnd = estStart.plusMinutes(expectedDuration);

            delayMinutes = (int) Duration.between(appt.getStartTime(), estStart).toMinutes();
            if (delayMinutes >= 10) {
                delayStatus = "RUNNING_LATE";
                statusDetail = "Scheduled for " + formatTime(appt.getStartTime()) + " • Running approx " + delayMinutes + "m late";
            } else if (delayMinutes <= -10) {
                delayStatus = "RUNNING_EARLY";
                statusDetail = "Scheduled for " + formatTime(appt.getStartTime()) + " • Est start " + formatTime(estStart);
            } else {
                delayStatus = "ON_TIME";
                statusDetail = "On schedule";
            }
        }

        return TimelineEtaDto.builder()
                .appointmentId(appt.getId())
                .branchId(appt.getBranch() != null ? appt.getBranch().getId() : null)
                .branchName(appt.getBranch() != null ? appt.getBranch().getName() : null)
                .barberId(appt.getBarber() != null ? appt.getBarber().getId() : null)
                .barberName(appt.getBarber() != null ? appt.getBarber().getFullName() : null)
                .customerId(appt.getCustomer() != null ? appt.getCustomer().getId() : null)
                .customerName(appt.getCustomer() != null ? appt.getCustomer().getFullName() : null)

                .serviceName(appt.getService() != null ? appt.getService().getName() : null)
                .status(appt.getStatus())
                .scheduledStart(appt.getStartTime())
                .scheduledEnd(appt.getEndTime())
                .actualArrival(appt.getActualArrival())
                .actualStart(appt.getActualStart())
                .actualEnd(appt.getActualEnd())
                .estimatedStart(estStart)
                .estimatedEnd(estEnd)
                .durationMinutes(expectedDuration)
                .bufferMinutes(buffer)
                .delayMinutes(delayMinutes)
                .delayStatus(delayStatus)
                .statusDetail(statusDetail)
                .queuePositionAhead(Math.max(0, queueIndex))
                .build();
    }

    private TimelineEtaDto buildStandaloneDto(Appointment appt, ZonedDateTime start, ZonedDateTime end, int delay, String status, String detail, int queuePos) {
        return TimelineEtaDto.builder()
                .appointmentId(appt.getId())
                .branchId(appt.getBranch() != null ? appt.getBranch().getId() : null)
                .branchName(appt.getBranch() != null ? appt.getBranch().getName() : null)
                .barberId(appt.getBarber() != null ? appt.getBarber().getId() : null)
                .barberName(appt.getBarber() != null ? appt.getBarber().getFullName() : null)
                .customerId(appt.getCustomer() != null ? appt.getCustomer().getId() : null)
                .customerName(appt.getCustomer() != null ? appt.getCustomer().getFullName() : null)
                .serviceName(appt.getService() != null ? appt.getService().getName() : null)
                .status(appt.getStatus())
                .scheduledStart(start)
                .scheduledEnd(end)
                .actualArrival(appt.getActualArrival())
                .actualStart(appt.getActualStart())
                .actualEnd(appt.getActualEnd())
                .estimatedStart(start)
                .estimatedEnd(end)
                .durationMinutes(appt.getDurationMinutes() != null ? appt.getDurationMinutes() : 30)
                .bufferMinutes(appt.getBufferMinutes() != null ? appt.getBufferMinutes() : 5)
                .delayMinutes(delay)
                .delayStatus(status)
                .statusDetail(detail)
                .queuePositionAhead(queuePos)
                .build();
    }

    private String formatTime(ZonedDateTime dt) {
        return String.format("%02d:%02d", dt.getHour(), dt.getMinute());
    }
}
