package com.barbershop.controller;

import com.barbershop.booking.DynamicAvailabilityEngine;
import com.barbershop.booking.DynamicEtaEngine;
import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.BarberScheduleException;
import com.barbershop.notification.NotificationDispatchService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BarberScheduleExceptionRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.AppointmentService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import org.springframework.messaging.simp.SimpMessagingTemplate;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/appointments")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class AppointmentTimelineController {

    private final AppointmentRepository appointmentRepository;
    private final BarberRepository barberRepository;
    private final BarberScheduleExceptionRepository exceptionRepository;
    private final DynamicAvailabilityEngine availabilityEngine;
    private final DynamicEtaEngine etaEngine;
    private final TenantAccessService tenantAccessService;
    private final SimpMessagingTemplate messagingTemplate;



    @GetMapping("/{appointmentId}/timeline")
    public ResponseEntity<DynamicEtaEngine.TimelineEtaDto> getTimeline(@PathVariable UUID appointmentId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        Appointment appt = tenantAccessService.requireAppointmentAccess(user, appointmentId);
        return ResponseEntity.ok(etaEngine.calculateEtaForAppointment(appt.getId()));
    }

    @GetMapping("/{appointmentId}/eta")
    public ResponseEntity<DynamicEtaEngine.TimelineEtaDto> getEta(@PathVariable UUID appointmentId) {
        return getTimeline(appointmentId);
    }

    @PostMapping("/{appointmentId}/arrive")
    @Transactional
    public ResponseEntity<DynamicEtaEngine.TimelineEtaDto> markArrived(@PathVariable UUID appointmentId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        Appointment appt = tenantAccessService.requireAppointmentAccess(user, appointmentId);

        if ("COMPLETED".equals(appt.getStatus()) || "CANCELLED".equals(appt.getStatus())) {
            throw new IllegalStateException("Cannot change status for a finished or cancelled appointment");
        }

        appt.setStatus("ARRIVED");
        if (appt.getActualArrival() == null) {
            appt.setActualArrival(ZonedDateTime.now());
        }
        Appointment saved = appointmentRepository.save(appt);

        DynamicEtaEngine.TimelineEtaDto dto = etaEngine.calculateEtaForAppointment(saved.getId());
        broadcastTimelineChange(saved.getBranch().getId(), saved.getId(), dto);

        return ResponseEntity.ok(dto);
    }

    @PostMapping("/{appointmentId}/start")
    @Transactional
    public ResponseEntity<DynamicEtaEngine.TimelineEtaDto> startService(@PathVariable UUID appointmentId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        Appointment appt = tenantAccessService.requireAppointmentAccess(user, appointmentId);

        if ("COMPLETED".equals(appt.getStatus()) || "CANCELLED".equals(appt.getStatus())) {
            throw new IllegalStateException("Cannot start a finished or cancelled appointment");
        }

        appt.setStatus("IN_SERVICE");
        if (appt.getActualStart() == null) {
            appt.setActualStart(ZonedDateTime.now());
        }
        if (appt.getActualArrival() == null) {
            appt.setActualArrival(appt.getActualStart());
        }
        Appointment saved = appointmentRepository.save(appt);

        DynamicEtaEngine.TimelineEtaDto dto = etaEngine.calculateEtaForAppointment(saved.getId());
        broadcastTimelineChange(saved.getBranch().getId(), saved.getId(), dto);

        return ResponseEntity.ok(dto);
    }

    @PostMapping("/{appointmentId}/complete")
    @Transactional
    public ResponseEntity<DynamicEtaEngine.TimelineEtaDto> completeService(@PathVariable UUID appointmentId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        Appointment appt = tenantAccessService.requireAppointmentAccess(user, appointmentId);

        appt.setStatus("COMPLETED");
        if (appt.getActualEnd() == null) {
            appt.setActualEnd(ZonedDateTime.now());
        }
        if (appt.getActualStart() == null) {
            appt.setActualStart(appt.getActualEnd().minusMinutes(appt.getDurationMinutes() != null ? appt.getDurationMinutes() : 30));
        }
        if (appt.getActualArrival() == null) {
            appt.setActualArrival(appt.getActualStart());
        }
        Appointment saved = appointmentRepository.save(appt);

        DynamicEtaEngine.TimelineEtaDto dto = etaEngine.calculateEtaForAppointment(saved.getId());
        broadcastTimelineChange(saved.getBranch().getId(), saved.getId(), dto);

        return ResponseEntity.ok(dto);
    }

    @GetMapping("/barbers/{barberId}/timeline")
    public ResponseEntity<List<DynamicEtaEngine.TimelineEtaDto>> getBarberTimeline(
            @PathVariable UUID barberId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime date) {
        ZonedDateTime targetDate = date != null ? date : ZonedDateTime.now();
        return ResponseEntity.ok(etaEngine.calculateBarberTodayTimeline(barberId, targetDate));
    }

    @GetMapping("/availability/dynamic")
    public ResponseEntity<List<DynamicAvailabilityEngine.AvailableSlot>> getDynamicAvailability(
            @RequestParam UUID branchId,
            @RequestParam(required = false) UUID barberId,
            @RequestParam UUID serviceId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime dateTime) {
        return ResponseEntity.ok(availabilityEngine.calculateAvailability(branchId, barberId, serviceId, dateTime));
    }

    @PostMapping("/admin/barbers/{barberId}/schedule-exceptions")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'BRANCH_MANAGER')")
    @Transactional
    public ResponseEntity<BarberScheduleException> addScheduleException(
            @PathVariable UUID barberId,
            @Valid @RequestBody ScheduleExceptionRequest request) {
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));

        BarberScheduleException exception = exceptionRepository.save(BarberScheduleException.builder()
                .barber(barber)
                .exceptionDate(request.getExceptionDate())
                .exceptionType(request.getExceptionType() != null ? request.getExceptionType() : "TEMPORARY_CHANGE")
                .startTime(request.getStartTime())
                .endTime(request.getEndTime())
                .isAvailable(Boolean.TRUE.equals(request.getIsAvailable()))
                .notes(request.getNotes())
                .build());

        return ResponseEntity.ok(exception);
    }

    @GetMapping("/admin/barbers/{barberId}/schedule-exceptions")
    public ResponseEntity<List<BarberScheduleException>> getScheduleExceptions(
            @PathVariable UUID barberId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return ResponseEntity.ok(exceptionRepository.findByBarberIdAndExceptionDate(barberId, date));
    }

    private void broadcastTimelineChange(UUID branchId, UUID appointmentId, DynamicEtaEngine.TimelineEtaDto dto) {
        try {
            if (branchId != null) {
                messagingTemplate.convertAndSend("/topic/queue/" + branchId, dto);
            }
            if (appointmentId != null) {
                messagingTemplate.convertAndSend("/topic/timeline/" + appointmentId, dto);
            }
        } catch (Exception ignored) {
        }
    }


    @Data
    public static class ScheduleExceptionRequest {
        @NotNull private LocalDate exceptionDate;
        private String exceptionType; // VACATION, SICK_LEAVE, HOLIDAY, SPECIAL_WORKING_DAY, TEMPORARY_CHANGE
        private LocalTime startTime;
        private LocalTime endTime;
        private Boolean isAvailable;
        private String notes;
    }
}
