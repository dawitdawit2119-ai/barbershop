package com.barbershop.booking;

import com.barbershop.crm.CustomerLifecycleService;
import com.barbershop.domain.Appointment;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.service.DigitalWaitlistService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

/**
 * When a branch closes or a barber takes leave, release overlapping future bookings
 * so the exclusion constraint and waitlist stay consistent.
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class BookingDisruptionService {

    private final AppointmentRepository appointmentRepository;
    private final DigitalWaitlistService digitalWaitlistService;
    private final CustomerLifecycleService customerLifecycleService;

    @Transactional
    public int cancelBranchDay(UUID branchId, LocalDate day, String reason) {
        ZoneId zone = ZoneId.systemDefault();
        ZonedDateTime dayStart = day.atStartOfDay(zone);
        ZonedDateTime dayEnd = day.plusDays(1).atStartOfDay(zone);
        List<Appointment> active = appointmentRepository.findActiveOnBranchDay(branchId, dayStart, dayEnd);
        return cancelAll(active, reason);
    }

    @Transactional
    public int cancelBarberDateRange(UUID barberId, LocalDate startDate, LocalDate endDate, String reason) {
        ZoneId zone = ZoneId.systemDefault();
        int cancelled = 0;
        LocalDate cursor = startDate;
        while (!cursor.isAfter(endDate)) {
            ZonedDateTime dayStart = cursor.atStartOfDay(zone);
            ZonedDateTime dayEnd = cursor.plusDays(1).atStartOfDay(zone);
            List<Appointment> active = appointmentRepository.findActiveOnBarberDay(barberId, dayStart, dayEnd);
            cancelled += cancelAll(active, reason);
            cursor = cursor.plusDays(1);
        }
        return cancelled;
    }

    private int cancelAll(List<Appointment> active, String reason) {
        int count = 0;
        ZonedDateTime now = ZonedDateTime.now();
        for (Appointment appointment : active) {
            if (appointment.getStartTime().isBefore(now)) {
                continue;
            }
            String note = appointment.getNotes() == null ? "" : appointment.getNotes() + " | ";
            appointment.setNotes(note + reason);
            appointment.setStatus("CANCELLED");
            appointment.setHoldExpiresAt(null);
            Appointment saved = appointmentRepository.save(appointment);
            customerLifecycleService.recordCancellation(appointment.getCustomer().getId());
            digitalWaitlistService.notifyWaitlistForCancelledSlot(saved);
            count++;
        }
        if (count > 0) {
            log.info("Cancelled {} appointments due to {}", count, reason);
        }
        return count;
    }
}
