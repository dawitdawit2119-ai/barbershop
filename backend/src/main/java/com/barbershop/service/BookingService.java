package com.barbershop.service;

import com.barbershop.booking.AvailabilityService;
import com.barbershop.crm.CustomerLifecycleService;
import com.barbershop.domain.*;
import com.barbershop.notification.AppointmentCreatedEvent;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.*;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.observability.BusinessMetrics;
import com.barbershop.settings.SettingsService;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import lombok.Builder;
import lombok.Data;

import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class BookingService {

    private static final BigDecimal PRICE_DRIFT_TOLERANCE_ETB = new BigDecimal("1.00");

    private final AppointmentRepository appointmentRepository;
    private final BranchRepository branchRepository;
    private final BarberRepository barberRepository;
    private final CustomerRepository customerRepository;
    private final ServiceRepository serviceRepository;
    private final ApplicationEventPublisher eventPublisher;
    private final BarberScheduleService barberScheduleService;
    private final AvailabilityService availabilityService;
    private final DynamicPricingService dynamicPricingService;
    private final TenantAccessService tenantAccessService;
    private final SettingsService settingsService;
    private final CustomerLifecycleService customerLifecycleService;
    private final DigitalWaitlistService digitalWaitlistService;
    private final BusinessMetrics businessMetrics;
    private final com.barbershop.marketing.MarketingAutomationService marketingAutomationService;

    @Data
    @Builder
    public static class BookingConfirmation {
        private UUID appointmentId;
        private UUID branchId;
        private String branchName;
        private UUID barberId;
        private String barberName;
        private UUID customerId;
        private String customerName;
        private UUID serviceId;
        private String serviceName;
        private ZonedDateTime startTime;
        private ZonedDateTime endTime;
        private String status;
        private java.math.BigDecimal priceEtb;
        private java.math.BigDecimal basePriceEtb;
        private java.math.BigDecimal surchargeEtb;
        private java.math.BigDecimal depositEtb;
        private Boolean depositPaid;
        private Boolean requiresPayment;
        private String pricingReason;
        private ZonedDateTime holdExpiresAt;
        private Integer durationMinutes;
    }

    @Data
    @Builder
    public static class FastestSlotOption {
        private UUID barberId;
        private String barberName;
        private java.math.BigDecimal barberRating;
        private ZonedDateTime startTime;
        private int durationMinutes;
        private java.math.BigDecimal priceEtb;
        private String pricingReason;
        private long historicalDemand;
        private double score;
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public BookingConfirmation createAppointment(UUID branchId, UUID barberId, UUID customerId, UUID serviceId, ZonedDateTime startTime) {
        return createAppointment(branchId, barberId, customerId, serviceId, startTime, null, null);
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public BookingConfirmation createAppointment(UUID branchId, UUID barberId, UUID customerId, UUID serviceId, ZonedDateTime startTime, String notes) {
        return createAppointment(branchId, barberId, customerId, serviceId, startTime, notes, null);
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public BookingConfirmation createAppointment(
            UUID branchId,
            UUID barberId,
            UUID customerId,
            UUID serviceId,
            ZonedDateTime startTime,
            String notes,
            BigDecimal expectedPriceEtb
    ) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        ServiceEntity service = serviceRepository.findById(serviceId)
                .orElseThrow(() -> new IllegalArgumentException("Service not found"));

        assertBarberBelongsToBranch(barber, branchId);
        assertServiceBelongsToBranch(service, branchId);
        assertBarberAvailableForBooking(barber);

        int duration = service.getDurationMinutes();
        ZonedDateTime endTime = startTime.plusMinutes(duration);

        availabilityService.validateBookableSlot(
                branchId,
                barberId,
                startTime.toLocalDate(),
                startTime.toLocalTime(),
                endTime.toLocalTime()
        );

        assertNoConflicts(barberId, branchId, startTime, endTime, null);

        var quote = dynamicPricingService.calculatePrice(serviceId, barberId, startTime);
        assertPriceMatchesQuote(expectedPriceEtb, quote.getFinalPriceEtb());

        UUID orgId = branch.getOrganization().getId();
        boolean newCustomer = !appointmentRepository
                .existsByCustomerIdAndBranchOrganizationId(customerId, orgId);
        BigDecimal deposit = calculateDeposit(orgId, quote.getFinalPriceEtb());
        boolean needsDeposit = deposit.compareTo(BigDecimal.ZERO) > 0;

        Appointment appointment = Appointment.builder()
                .branch(branch)
                .barber(barber)
                .customer(customer)
                .service(service)
                .startTime(startTime)
                .endTime(endTime)
                .durationMinutes(duration)
                .quotedPriceEtb(quote.getFinalPriceEtb())
                .depositEtb(deposit)
                .depositPaid(false)
                .holdExpiresAt(needsDeposit
                        ? ZonedDateTime.now().plusMinutes(settingsService.getDepositHoldMinutes(orgId))
                        : null)
                .status(needsDeposit ? "PENDING_PAYMENT" : "BOOKED")
                .notes(notes)
                .build();

        try {
            Appointment saved = appointmentRepository.saveAndFlush(appointment);
            businessMetrics.recordBookingCreated();

            if (newCustomer) {
                marketingAutomationService.fire(com.barbershop.marketing.MarketingEvent.of(
                        "NEW_CUSTOMER",
                        orgId,
                        customerId,
                        branchId,
                        serviceId,
                        barberId,
                        quote.getFinalPriceEtb(),
                        customer.getTotalVisits() != null ? customer.getTotalVisits() : 0
                ));
            }

            eventPublisher.publishEvent(new AppointmentCreatedEvent(
                    saved.getId(),
                    customer.getFullName(),
                    customer.getPhone(),
                    barber.getFullName(),
                    service.getName(),
                    startTime
            ));

            return toConfirmation(saved);
        } catch (DataIntegrityViolationException ex) {
            businessMetrics.recordBookingConflict();
            throw new IllegalStateException("Selected time slot is already booked for this barber", ex);
        }
    }

    @Transactional
    public BookingConfirmation cancelAppointment(UUID appointmentId, AuthenticatedUser authUser) {
        Appointment appointment = tenantAccessService.requireAppointmentAccess(authUser, appointmentId);

        if (!Set.of("BOOKED", "PENDING_PAYMENT").contains(appointment.getStatus())) {
            throw new IllegalStateException("Only upcoming bookings can be cancelled");
        }

        int noticeHours = 0;
        if (appointment.getBranch() != null && appointment.getBranch().getOrganization() != null) {
            noticeHours = settingsService.getCancellationNoticeHours(appointment.getBranch().getOrganization().getId());
        }

        if (noticeHours > 0 && appointment.getStartTime() != null) {
            ZonedDateTime deadline = appointment.getStartTime().minusHours(noticeHours);
            if (ZonedDateTime.now().isAfter(deadline)) {
                throw new IllegalStateException(
                        "Cancellation must be at least " + noticeHours + " hours before appointment");
            }
        }

        return cancelAndRelease(appointment, true);
    }


    /**
     * Staff/barber cancel or system release (deposit fail / hold expiry) — always notifies waitlist.
     */
    @Transactional
    public BookingConfirmation cancelAndRelease(Appointment appointment, boolean recordCustomerCancellation) {
        appointment.setStatus("CANCELLED");
        appointment.setHoldExpiresAt(null);
        Appointment saved = appointmentRepository.save(appointment);
        if (recordCustomerCancellation) {
            customerLifecycleService.recordCancellation(appointment.getCustomer().getId());
        }
        digitalWaitlistService.notifyWaitlistForCancelledSlot(saved);
        return toConfirmation(saved);
    }

    @Transactional
    public int expireUnpaidDepositHolds() {
        List<Appointment> expired = appointmentRepository.findExpiredPaymentHolds(ZonedDateTime.now());
        for (Appointment appointment : expired) {
            UUID orgId = appointment.getBranch() != null && appointment.getBranch().getOrganization() != null
                    ? appointment.getBranch().getOrganization().getId()
                    : null;
            marketingAutomationService.fire(com.barbershop.marketing.MarketingEvent.of(
                    "ABANDONED_BOOKING",
                    orgId,
                    appointment.getCustomer() != null ? appointment.getCustomer().getId() : null,
                    appointment.getBranch() != null ? appointment.getBranch().getId() : null,
                    appointment.getService() != null ? appointment.getService().getId() : null,
                    appointment.getBarber() != null ? appointment.getBarber().getId() : null,
                    appointment.getQuotedPriceEtb(),
                    appointment.getCustomer() != null && appointment.getCustomer().getTotalVisits() != null
                            ? appointment.getCustomer().getTotalVisits() : 0
            ));
            cancelAndRelease(appointment, false);
        }
        return expired.size();
    }

    @Transactional
    public int markAutoNoShows() {
        ZonedDateTime now = ZonedDateTime.now();
        // Look back at most 1 day to keep the scan bounded.
        ZonedDateTime windowStart = now.minusDays(1);
        List<Appointment> candidates = appointmentRepository.findStaleUnarrivedAppointments(windowStart, now);
        int marked = 0;
        for (Appointment appointment : candidates) {
            UUID orgId = appointment.getBranch() != null && appointment.getBranch().getOrganization() != null
                    ? appointment.getBranch().getOrganization().getId()
                    : null;
            int grace = orgId != null ? settingsService.getNoShowGraceMinutes(orgId) : 15;
            if (appointment.getStartTime() == null || !appointment.getStartTime().plusMinutes(grace).isBefore(now)) {
                continue;
            }
            appointment.setStatus("NO_SHOW");
            appointment.setHoldExpiresAt(null);
            appointmentRepository.save(appointment);
            if (appointment.getCustomer() != null) {
                customerLifecycleService.recordNoShow(appointment.getCustomer().getId());
            }
            marked++;
        }
        return marked;
    }


    @Transactional(readOnly = true)
    public BookingConfirmation getBookingStatus(UUID appointmentId, AuthenticatedUser user) {
        Appointment appointment = tenantAccessService.requireAppointmentAccess(user, appointmentId);
        return toConfirmation(appointment);
    }

    public FastestSlotOption findFastestAvailable(UUID branchId, UUID serviceId, ZonedDateTime date) {
        List<FastestSlotOption> ranked = rankAvailableSlots(branchId, serviceId, date, 1);
        return ranked.isEmpty() ? null : ranked.get(0);
    }

    public List<FastestSlotOption> rankAvailableSlots(UUID branchId, UUID serviceId, ZonedDateTime date, int limit) {
        ServiceEntity service = serviceRepository.findById(serviceId)
                .orElseThrow(() -> new IllegalArgumentException("Service not found"));

        ZonedDateTime lookbackStart = ZonedDateTime.now().minusDays(28);
        Map<Integer, Long> hourlyFill = new HashMap<>();
        for (Object[] row : appointmentRepository.countBookingsByHourForBranch(branchId, lookbackStart, ZonedDateTime.now())) {
            hourlyFill.put(((Number) row[0]).intValue(), ((Number) row[1]).longValue());
        }
        long maxFill = hourlyFill.values().stream().mapToLong(Long::longValue).max().orElse(0);

        return barberRepository.findByBranchIdAndIsAvailableTrue(branchId).stream()
                .flatMap(barber -> getAvailableSlots(barber.getId(), serviceId, date).stream()
                        .map(slot -> {
                            var quote = dynamicPricingService.calculatePrice(serviceId, barber.getId(), slot);
                            long demand = hourlyFill.getOrDefault(slot.getHour(), 0L);
                            double rating = barber.getRating() != null ? barber.getRating().doubleValue() : 3.5;
                            double demandScore = maxFill == 0 ? 0.5 : 1.0 - ((double) demand / maxFill);
                            double score = -slot.toEpochSecond()
                                    + (rating * 3600)
                                    + (demandScore * 1800)
                                    - quote.getFinalPriceEtb().doubleValue();
                            return FastestSlotOption.builder()
                                    .barberId(barber.getId())
                                    .barberName(barber.getFullName())
                                    .barberRating(barber.getRating())
                                    .startTime(slot)
                                    .durationMinutes(service.getDurationMinutes())
                                    .priceEtb(quote.getFinalPriceEtb())
                                    .pricingReason(quote.getPricingReason())
                                    .historicalDemand(demand)
                                    .score(score)
                                    .build();
                        }))
                .sorted(Comparator.comparingDouble(FastestSlotOption::getScore).reversed()
                        .thenComparing(FastestSlotOption::getStartTime))
                .limit(Math.max(1, limit))
                .toList();
    }

    public List<ZonedDateTime> getAvailableSlots(UUID barberId, UUID serviceId, ZonedDateTime date) {
        int duration = 30;
        if (serviceId != null) {
            ServiceEntity service = serviceRepository.findById(serviceId).orElse(null);
            if (service != null) {
                duration = service.getDurationMinutes();
            }
        }
        int slotStep = Math.max(15, Math.min(duration, 30));
        List<ZonedDateTime> availableSlots = new ArrayList<>();

        LocalDate localDate = date.toLocalDate();
        ZoneId zone = date.getZone();

        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        if (!Boolean.TRUE.equals(barber.getIsAvailable())) {
            return availableSlots;
        }
        UUID branchId = barber.getBranch().getId();

        if (availabilityService.isBranchClosed(branchId, localDate)
                || availabilityService.isBarberOnTimeOff(barberId, localDate)) {
            return availableSlots;
        }

        var workingHours = barberScheduleService.getWorkingHours(barberId, localDate);
        if (workingHours.isEmpty()) {
            return availableSlots;
        }

        BarberScheduleService.WorkingHours hours = workingHours.get();
        ZonedDateTime windowStart = localDate.atTime(hours.startTime()).atZone(zone);
        ZonedDateTime windowEnd = localDate.atTime(hours.endTime()).atZone(zone);
        int buffer = availabilityService.getBufferMinutesForBranch(branchId);

        ZonedDateTime now = ZonedDateTime.now();
        ZonedDateTime cursor = windowStart;
        while (!cursor.plusMinutes(duration).isAfter(windowEnd)) {
            ZonedDateTime slotEnd = cursor.plusMinutes(duration);
            if (!cursor.isBefore(now)
                    && !availabilityService.isSlotBlocked(branchId, barberId, localDate,
                    cursor.toLocalTime(), slotEnd.toLocalTime())) {
                ZonedDateTime checkStart = cursor.minusMinutes(buffer);
                ZonedDateTime checkEnd = slotEnd.plusMinutes(buffer);
                List<Appointment> conflicts = appointmentRepository.findConflictingAppointments(
                        barberId, checkStart, checkEnd);
                if (conflicts.isEmpty()) {
                    availableSlots.add(cursor);
                }
            }
            cursor = cursor.plusMinutes(slotStep);
        }

        return availableSlots;
    }

    void assertNoConflicts(
            UUID barberId,
            UUID branchId,
            ZonedDateTime startTime,
            ZonedDateTime endTime,
            UUID excludeAppointmentId
    ) {
        int buffer = availabilityService.getBufferMinutesForBranch(branchId);
        ZonedDateTime checkStart = startTime.minusMinutes(buffer);
        ZonedDateTime checkEnd = endTime.plusMinutes(buffer);
        List<Appointment> conflicts = appointmentRepository.findConflictingAppointments(
                barberId, checkStart, checkEnd);
        boolean blocked = conflicts.stream()
                .anyMatch(c -> excludeAppointmentId == null || !c.getId().equals(excludeAppointmentId));
        if (blocked) {
            businessMetrics.recordBookingConflict();
            throw new IllegalStateException("Selected time slot is already booked for this barber");
        }
    }

    static void assertBarberBelongsToBranch(Barber barber, UUID branchId) {
        if (barber.getBranch() == null || !branchId.equals(barber.getBranch().getId())) {
            throw new IllegalArgumentException("Barber does not belong to the selected branch");
        }
    }

    static void assertServiceBelongsToBranch(ServiceEntity service, UUID branchId) {
        if (service.getBranch() == null || !branchId.equals(service.getBranch().getId())) {
            throw new IllegalArgumentException("Service does not belong to the selected branch");
        }
    }

    static void assertBarberAvailableForBooking(Barber barber) {
        if (!Boolean.TRUE.equals(barber.getIsAvailable())) {
            throw new IllegalStateException("Barber is currently unavailable for booking");
        }
    }

    static void assertPriceMatchesQuote(BigDecimal expectedPriceEtb, BigDecimal livePrice) {
        if (expectedPriceEtb == null || livePrice == null) {
            return;
        }
        if (expectedPriceEtb.subtract(livePrice).abs().compareTo(PRICE_DRIFT_TOLERANCE_ETB) > 0) {
            throw new IllegalStateException(
                    "Price changed since quote (was " + expectedPriceEtb.toPlainString()
                            + " ETB, now " + livePrice.toPlainString()
                            + " ETB). Refresh the quote and try again.");
        }
    }

    private BookingConfirmation toConfirmation(Appointment appointment) {
        BigDecimal locked = appointment.getQuotedPriceEtb();
        BigDecimal base;
        BigDecimal finalPrice;
        String reason;
        if (locked != null) {
            finalPrice = locked;
            base = appointment.getService().getPriceEtb();
            reason = "Locked at booking";
        } else {
            var quote = dynamicPricingService.calculatePrice(
                    appointment.getService().getId(),
                    appointment.getBarber().getId(),
                    appointment.getStartTime());
            finalPrice = quote.getFinalPriceEtb();
            base = quote.getBasePriceEtb();
            reason = quote.getPricingReason();
        }

        return BookingConfirmation.builder()
                .appointmentId(appointment.getId())
                .branchId(appointment.getBranch().getId())
                .branchName(appointment.getBranch().getName())
                .barberId(appointment.getBarber().getId())
                .barberName(appointment.getBarber().getFullName())
                .customerId(appointment.getCustomer().getId())
                .customerName(appointment.getCustomer().getFullName())
                .serviceId(appointment.getService().getId())
                .serviceName(appointment.getService().getName())
                .startTime(appointment.getStartTime())
                .endTime(appointment.getEndTime())
                .status(appointment.getStatus())
                .basePriceEtb(base)
                .surchargeEtb(finalPrice.subtract(base))
                .pricingReason(reason)
                .priceEtb(finalPrice)
                .depositEtb(appointment.getDepositEtb())
                .depositPaid(Boolean.TRUE.equals(appointment.getDepositPaid()))
                .requiresPayment("PENDING_PAYMENT".equals(appointment.getStatus()))
                .holdExpiresAt(appointment.getHoldExpiresAt())
                .durationMinutes(appointment.getDurationMinutes() != null
                        ? appointment.getDurationMinutes()
                        : appointment.getService().getDurationMinutes())
                .build();
    }

    private BigDecimal calculateDeposit(UUID orgId, BigDecimal priceEtb) {
        BigDecimal pct = settingsService.getBookingDepositPercent(orgId);
        if (pct.compareTo(BigDecimal.ZERO) <= 0 || priceEtb == null) {
            return BigDecimal.ZERO;
        }
        return priceEtb.multiply(pct).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }
}
