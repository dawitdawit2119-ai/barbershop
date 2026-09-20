package com.barbershop.service;

import com.barbershop.booking.AvailabilityService;
import com.barbershop.crm.CustomerLifecycleService;
import com.barbershop.domain.Appointment;
import com.barbershop.domain.Barber;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.repository.AppointmentRepository;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.review.ReviewRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.settings.SettingsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AppointmentService {

    private static final Set<String> ACTIVE_STATUSES = Set.of("BOOKED", "PENDING_PAYMENT", "ARRIVED", "IN_SERVICE");
    private static final Set<String> VALID_TRANSITIONS_FROM = Set.of("BOOKED", "PENDING_PAYMENT", "ARRIVED", "IN_SERVICE");

    private final AppointmentRepository appointmentRepository;
    private final ReviewRepository reviewRepository;
    private final CustomerLifecycleService customerLifecycleService;
    private final AvailabilityService availabilityService;
    private final BarberRepository barberRepository;
    private final ServiceRepository serviceRepository;
    private final DigitalWaitlistService digitalWaitlistService;
    private final SettingsService settingsService;
    private final DynamicPricingService dynamicPricingService;

    @Data
    @Builder
    public static class AppointmentSummary {
        private UUID id;
        private UUID customerId;
        private String customerName;
        private String customerPhone;
        private String serviceName;
        private int durationMinutes;
        private BigDecimal servicePriceEtb;
        private ZonedDateTime startTime;
        private ZonedDateTime endTime;
        private String status;
        private String notes;
        private UUID barberId;
        private String barberName;
        private Boolean arrivedLate;
    }

    @Transactional(readOnly = true)
    public List<AppointmentSummary> getReviewableAppointments(UUID customerId) {
        ZonedDateTime now = ZonedDateTime.now();
        return appointmentRepository.findByCustomerIdAndStatusOrderByStartTimeDesc(customerId, "COMPLETED")
                .stream()
                .filter(a -> !reviewRepository.existsByAppointment_Id(a.getId()))
                .filter(a -> {
                    if (a.getBranch() == null || a.getBranch().getOrganization() == null) {
                        return true;
                    }
                    int days = settingsService.getReviewSubmitWindowDays(a.getBranch().getOrganization().getId());
                    if (days <= 0) return true;
                    ZonedDateTime end = a.getEndTime() != null ? a.getEndTime() : a.getStartTime();
                    return end == null || !end.plusDays(days).isBefore(now);
                })
                .limit(10)
                .map(this::toSummary)
                .toList();
    }

    public List<AppointmentSummary> getUpcomingAppointments(UUID customerId) {
        return appointmentRepository.findByCustomerIdAndStatusInOrderByStartTimeAsc(
                        customerId, List.of("BOOKED", "PENDING_PAYMENT", "ARRIVED", "IN_SERVICE"))
                .stream()
                .map(this::toSummary)
                .toList();
    }

    public List<AppointmentSummary> getBarberTodayAppointments(UUID barberId) {
        ZonedDateTime startOfDay = LocalDate.now().atStartOfDay(ZoneId.systemDefault());
        ZonedDateTime endOfDay = startOfDay.plusDays(1);

        return appointmentRepository.findByBarberIdAndStartTimeBetweenOrderByStartTimeAsc(barberId, startOfDay, endOfDay)
                .stream()
                .map(this::toSummary)
                .toList();
    }

    public AppointmentSummary getNextAppointment(UUID barberId) {
        ZonedDateTime startOfDay = LocalDate.now().atStartOfDay(ZoneId.systemDefault());
        ZonedDateTime endOfDay = startOfDay.plusDays(1);

        return appointmentRepository
                .findByBarberIdAndStartTimeBetweenOrderByStartTimeAsc(barberId, startOfDay, endOfDay)
                .stream()
                .filter(a -> ACTIVE_STATUSES.contains(a.getStatus()))
                .findFirst()
                .map(this::toSummary)
                .orElse(null);
    }

    @Transactional
    public AppointmentSummary updateStatus(UUID appointmentId, String newStatus) {
        Appointment appointment = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));

        String currentStatus = appointment.getStatus();
        if (!VALID_TRANSITIONS_FROM.contains(currentStatus)) {
            throw new IllegalStateException("Cannot update appointment in status: " + currentStatus);
        }

        switch (newStatus) {
            case "ARRIVED" -> {
                if (!Set.of("BOOKED", "PENDING_PAYMENT").contains(currentStatus)) {
                    throw new IllegalStateException("Can only mark arrived from BOOKED or PENDING_PAYMENT");
                }
                applyLateArrivalPolicy(appointment);
            }
            case "IN_SERVICE" -> {
                if (!Set.of("BOOKED", "PENDING_PAYMENT", "ARRIVED").contains(currentStatus)) {
                    throw new IllegalStateException("Can only start service from BOOKED, PENDING_PAYMENT, or ARRIVED");
                }
            }
            case "COMPLETED" -> throw new IllegalStateException(
                    "Use POST /appointments/{id}/complete for checkout and completion");
            case "CANCELLED" -> {
                if (!Set.of("BOOKED", "PENDING_PAYMENT", "ARRIVED").contains(currentStatus)) {
                    throw new IllegalStateException("Cannot cancel appointment in status: " + currentStatus);
                }
                appointment.setStatus("CANCELLED");
                appointment.setHoldExpiresAt(null);
                Appointment cancelled = appointmentRepository.save(appointment);
                customerLifecycleService.recordCancellation(appointment.getCustomer().getId());
                digitalWaitlistService.notifyWaitlistForCancelledSlot(cancelled);
                return toSummary(cancelled);
            }
            case "NO_SHOW" -> {
                if (!Set.of("BOOKED", "PENDING_PAYMENT", "ARRIVED").contains(currentStatus)) {
                    throw new IllegalStateException("Cannot mark no-show from status: " + currentStatus);
                }
                appointment.setHoldExpiresAt(null);
                customerLifecycleService.recordNoShow(appointment.getCustomer().getId());
            }
            default -> throw new IllegalArgumentException("Unsupported status: " + newStatus);
        }

        appointment.setStatus(newStatus);
        if (!"PENDING_PAYMENT".equals(newStatus)) {
            appointment.setHoldExpiresAt(null);
        }
        return toSummary(appointmentRepository.save(appointment));
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public AppointmentSummary reschedule(
            UUID appointmentId,
            UUID barberId,
            ZonedDateTime startTime,
            AuthenticatedUser authUser
    ) {
        Appointment appointment = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));

        if (!Set.of("BOOKED", "PENDING_PAYMENT").contains(appointment.getStatus())) {
            throw new IllegalStateException("Only upcoming bookings can be rescheduled");
        }
        if (startTime == null) {
            throw new IllegalArgumentException("startTime is required");
        }

        if ("CUSTOMER".equals(authUser.getRole())
                && (authUser.getCustomerId() == null
                || !authUser.getCustomerId().equals(appointment.getCustomer().getId()))) {
            throw new org.springframework.security.access.AccessDeniedException("Not your appointment");
        }

        Barber barber = appointment.getBarber();
        if (barberId != null && !barberId.equals(barber.getId())) {
            barber = barberRepository.findById(barberId)
                    .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
            BookingService.assertBarberBelongsToBranch(barber, appointment.getBranch().getId());
        }
        BookingService.assertBarberAvailableForBooking(barber);

        int duration = appointment.getDurationMinutes() != null
                ? appointment.getDurationMinutes()
                : appointment.getService().getDurationMinutes();
        ZonedDateTime endTime = startTime.plusMinutes(duration);

        availabilityService.validateBookableSlot(
                appointment.getBranch().getId(),
                barber.getId(),
                startTime.toLocalDate(),
                startTime.toLocalTime(),
                endTime.toLocalTime()
        );

        int buffer = availabilityService.getBufferMinutesForBranch(appointment.getBranch().getId());
        List<Appointment> conflicts = appointmentRepository.findConflictingAppointments(
                barber.getId(), startTime.minusMinutes(buffer), endTime.plusMinutes(buffer));
        boolean blocked = conflicts.stream().anyMatch(c -> !c.getId().equals(appointmentId));
        if (blocked) {
            throw new IllegalStateException("Selected time slot is already booked for this barber");
        }

        appointment.setBarber(barber);
        appointment.setStartTime(startTime);
        appointment.setEndTime(endTime);

        // Re-lock price for the new slot/barber.
        var quote = dynamicPricingService.calculatePrice(
                appointment.getService().getId(), barber.getId(), startTime);
        appointment.setQuotedPriceEtb(quote.getFinalPriceEtb());

        try {
            return toSummary(appointmentRepository.saveAndFlush(appointment));
        } catch (DataIntegrityViolationException ex) {
            throw new IllegalStateException("Selected time slot is already booked for this barber", ex);
        }
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public AppointmentSummary changeService(
            UUID appointmentId,
            UUID serviceId,
            BigDecimal expectedPriceEtb,
            AuthenticatedUser authUser
    ) {
        Appointment appointment = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));

        if ("CUSTOMER".equals(authUser.getRole())
                && (authUser.getCustomerId() == null
                || !authUser.getCustomerId().equals(appointment.getCustomer().getId()))) {
            throw new org.springframework.security.access.AccessDeniedException("Not your appointment");
        }
        if (!Set.of("BOOKED", "PENDING_PAYMENT").contains(appointment.getStatus())) {
            throw new IllegalStateException("Only upcoming bookings can change service");
        }

        ServiceEntity service = serviceRepository.findById(serviceId)
                .orElseThrow(() -> new IllegalArgumentException("Service not found"));
        BookingService.assertServiceBelongsToBranch(service, appointment.getBranch().getId());
        BookingService.assertBarberAvailableForBooking(appointment.getBarber());

        int duration = service.getDurationMinutes();
        ZonedDateTime startTime = appointment.getStartTime();
        ZonedDateTime endTime = startTime.plusMinutes(duration);

        availabilityService.validateBookableSlot(
                appointment.getBranch().getId(),
                appointment.getBarber().getId(),
                startTime.toLocalDate(),
                startTime.toLocalTime(),
                endTime.toLocalTime()
        );

        int buffer = availabilityService.getBufferMinutesForBranch(appointment.getBranch().getId());
        List<Appointment> conflicts = appointmentRepository.findConflictingAppointments(
                appointment.getBarber().getId(),
                startTime.minusMinutes(buffer),
                endTime.plusMinutes(buffer));
        boolean blocked = conflicts.stream().anyMatch(c -> !c.getId().equals(appointmentId));
        if (blocked) {
            throw new IllegalStateException(
                    "New service duration overlaps another appointment or buffer window");
        }

        var quote = dynamicPricingService.calculatePrice(
                serviceId, appointment.getBarber().getId(), startTime);
        BookingService.assertPriceMatchesQuote(expectedPriceEtb, quote.getFinalPriceEtb());

        UUID orgId = appointment.getBranch().getOrganization().getId();
        BigDecimal depositPct = settingsService.getBookingDepositPercent(orgId);
        BigDecimal deposit = BigDecimal.ZERO;
        if (depositPct.compareTo(BigDecimal.ZERO) > 0) {
            deposit = quote.getFinalPriceEtb()
                    .multiply(depositPct)
                    .divide(BigDecimal.valueOf(100), 2, java.math.RoundingMode.HALF_UP);
        }

        appointment.setService(service);
        appointment.setDurationMinutes(duration);
        appointment.setEndTime(endTime);
        appointment.setQuotedPriceEtb(quote.getFinalPriceEtb());
        appointment.setDepositEtb(deposit);

        boolean needsDeposit = deposit.compareTo(BigDecimal.ZERO) > 0
                && !Boolean.TRUE.equals(appointment.getDepositPaid());
        if (needsDeposit) {
            appointment.setStatus("PENDING_PAYMENT");
            appointment.setHoldExpiresAt(ZonedDateTime.now()
                    .plusMinutes(settingsService.getDepositHoldMinutes(orgId)));
        } else {
            if ("PENDING_PAYMENT".equals(appointment.getStatus())) {
                appointment.setStatus("BOOKED");
            }
            appointment.setHoldExpiresAt(null);
        }

        try {
            return toSummary(appointmentRepository.saveAndFlush(appointment));
        } catch (DataIntegrityViolationException ex) {
            throw new IllegalStateException("Selected time slot is already booked for this barber", ex);
        }
    }

    private void applyLateArrivalPolicy(Appointment appointment) {
        ZonedDateTime now = ZonedDateTime.now();
        if (!now.isAfter(appointment.getStartTime())) {
            return;
        }
        UUID orgId = appointment.getBranch().getOrganization().getId();
        int lateGrace = settingsService.getLateArrivalGraceMinutes(orgId);
        int noShowGrace = settingsService.getNoShowGraceMinutes(orgId);
        if (now.isAfter(appointment.getStartTime().plusMinutes(noShowGrace))) {
            throw new IllegalStateException(
                    "Customer is past the no-show grace window (" + noShowGrace
                            + " min). Mark NO_SHOW or reschedule.");
        }
        if (now.isAfter(appointment.getStartTime().plusMinutes(lateGrace))) {
            String note = appointment.getNotes() == null ? "" : appointment.getNotes() + " | ";
            appointment.setNotes(note + "ARRIVED_LATE");
        }
    }

    private AppointmentSummary toSummary(Appointment appointment) {
        BigDecimal price = appointment.getQuotedPriceEtb() != null
                ? appointment.getQuotedPriceEtb()
                : appointment.getService().getPriceEtb();
        int duration = appointment.getDurationMinutes() != null
                ? appointment.getDurationMinutes()
                : appointment.getService().getDurationMinutes();
        boolean late = appointment.getNotes() != null && appointment.getNotes().contains("ARRIVED_LATE");
        return AppointmentSummary.builder()
                .id(appointment.getId())
                .customerId(appointment.getCustomer().getId())
                .customerName(appointment.getCustomer().getFullName())
                .customerPhone(appointment.getCustomer().getPhone())
                .serviceName(appointment.getService().getName())
                .durationMinutes(duration)
                .servicePriceEtb(price)
                .startTime(appointment.getStartTime())
                .endTime(appointment.getEndTime())
                .status(appointment.getStatus())
                .notes(appointment.getNotes())
                .barberId(appointment.getBarber().getId())
                .barberName(appointment.getBarber().getFullName())
                .arrivedLate(late)
                .build();
    }
}
