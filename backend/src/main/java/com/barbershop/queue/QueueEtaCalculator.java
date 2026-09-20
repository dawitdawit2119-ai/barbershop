package com.barbershop.queue;

import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.WalkinQueue;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.settings.SettingsService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class QueueEtaCalculator {

    private static final Set<String> UPCOMING_APPT = Set.of(
            "PENDING_PAYMENT", "BOOKED", "ARRIVED", "IN_SERVICE");

    private final AppointmentRepository appointmentRepository;
    private final BarberRepository barberRepository;
    private final SettingsService settingsService;

    @Value("${queue.default-service-minutes:25}")
    private int defaultServiceMinutes;

    @Value("${booking.buffer-minutes:5}")
    private int defaultBufferMinutes;

    public int calculateWaitForNewEntry(List<WalkinQueue> activeQueue, UUID barberId, int newServiceMinutes) {
        int total = 0;
        int buffer = bufferForQueue(activeQueue);

        total += remainingMinutesForBarberInChair(activeQueue, barberId);
        total += upcomingAppointmentHoldMinutes(activeQueue, barberId);

        for (WalkinQueue item : activeQueue) {
            if ("IN_CHAIR".equals(item.getStatus())) {
                continue;
            }
            if (!countsTowardBarber(item, barberId)) {
                continue;
            }
            total += serviceMinutesFor(item) + buffer;
        }

        return total;
    }

    public void applyRecalculatedEtas(List<WalkinQueue> activeQueue) {
        for (int i = 0; i < activeQueue.size(); i++) {
            int wait = calculateWaitAtPosition(activeQueue, i);
            activeQueue.get(i).setEstimatedWaitMinutes(wait);
        }
    }

    private int calculateWaitAtPosition(List<WalkinQueue> queue, int position) {
        WalkinQueue target = queue.get(position);
        UUID barberId = target.getBarber() != null ? target.getBarber().getId() : null;
        int buffer = bufferForQueue(queue);

        int total = remainingMinutesForBarberInChair(queue, barberId);
        total += upcomingAppointmentHoldMinutes(queue, barberId);

        for (int i = 0; i < position; i++) {
            WalkinQueue ahead = queue.get(i);
            if ("IN_CHAIR".equals(ahead.getStatus())) {
                continue;
            }
            if (!countsTowardBarber(ahead, barberId)) {
                continue;
            }
            // Priority: higher-priority tickets ahead already ordered; ETA still sums ahead of position.
            total += serviceMinutesFor(ahead) + buffer;
        }

        return total;
    }

    private boolean countsTowardBarber(WalkinQueue item, UUID barberId) {
        if (barberId == null) {
            return true;
        }
        if (item.getBarber() != null && !barberId.equals(item.getBarber().getId())) {
            return false;
        }
        // Preferred barber offline → treat as any-barber for ETA once cleared; if still assigned
        // to an unavailable barber, don't inflate wait for other chairs.
        if (item.getBarber() != null) {
            Barber barber = barberRepository.findById(item.getBarber().getId()).orElse(null);
            return barber == null || Boolean.TRUE.equals(barber.getIsAvailable());
        }
        return true;
    }

    /**
     * Appointments take the chair before walk-ins: add hold minutes for upcoming booked work.
     */
    private int upcomingAppointmentHoldMinutes(List<WalkinQueue> queue, UUID barberId) {
        if (queue.isEmpty() || queue.get(0).getBranch() == null) {
            return 0;
        }
        UUID branchId = queue.get(0).getBranch().getId();
        UUID orgId;
        try {
            orgId = settingsService.getOrganizationIdForBranch(branchId);
        } catch (Exception ex) {
            return 0;
        }
        int holdMinutes = settingsService.getAppointmentChairHoldMinutes(orgId);
        ZonedDateTime now = ZonedDateTime.now();
        ZonedDateTime until = now.plusMinutes(holdMinutes);

        if (barberId != null) {
            return sumAppointmentMinutes(barberId, now, until);
        }

        // Any-barber walk-in: use the lightest upcoming appointment load among available barbers.
        List<Barber> barbers = barberRepository.findByBranchIdAndIsAvailableTrue(branchId);
        if (barbers.isEmpty()) {
            return 0;
        }
        return barbers.stream()
                .mapToInt(b -> sumAppointmentMinutes(b.getId(), now, until))
                .min()
                .orElse(0);
    }

    private int sumAppointmentMinutes(UUID barberId, ZonedDateTime now, ZonedDateTime until) {
        List<Appointment> upcoming = appointmentRepository
                .findByBarberIdAndStartTimeBetween(barberId, now.minusMinutes(5), until);
        int total = 0;
        for (Appointment appt : upcoming) {
            if (!UPCOMING_APPT.contains(appt.getStatus())) {
                continue;
            }
            if ("IN_SERVICE".equals(appt.getStatus())) {
                continue; // already counted via remainingMinutesForBarberInChair
            }
            int duration = appt.getDurationMinutes() != null
                    ? appt.getDurationMinutes()
                    : (appt.getService() != null ? appt.getService().getDurationMinutes() : defaultServiceMinutes);
            total += Math.max(1, duration);
        }
        return total;
    }

    private int bufferForQueue(List<WalkinQueue> queue) {
        if (queue.isEmpty() || queue.get(0).getBranch() == null) {
            return defaultBufferMinutes;
        }
        try {
            return settingsService.getBookingBufferMinutesForBranch(queue.get(0).getBranch().getId());
        } catch (Exception ex) {
            return defaultBufferMinutes;
        }
    }

    private int remainingMinutesForBarberInChair(List<WalkinQueue> queue, UUID barberId) {
        for (WalkinQueue item : queue) {
            if (!"IN_CHAIR".equals(item.getStatus())) {
                continue;
            }
            if (barberId != null && item.getBarber() != null
                    && !barberId.equals(item.getBarber().getId())) {
                continue;
            }
            return estimateRemainingInChair(item.getBarber() != null ? item.getBarber().getId() : null);
        }
        return 0;
    }

    private int estimateRemainingInChair(UUID barberId) {
        if (barberId == null) {
            return defaultServiceMinutes / 2;
        }

        ZonedDateTime now = ZonedDateTime.now();
        List<Appointment> inService = appointmentRepository.findByBarberIdAndStatus(barberId, "IN_SERVICE");

        for (Appointment appt : inService) {
            if (appt.getEndTime() != null && appt.getEndTime().isAfter(now)) {
                long minutes = java.time.Duration.between(now, appt.getEndTime()).toMinutes();
                return (int) Math.max(1, minutes);
            }
        }

        return defaultServiceMinutes / 2;
    }

    private int serviceMinutesFor(WalkinQueue item) {
        if (item.getServiceDurationMinutes() != null && item.getServiceDurationMinutes() > 0) {
            return item.getServiceDurationMinutes();
        }
        return defaultServiceMinutes;
    }
}
