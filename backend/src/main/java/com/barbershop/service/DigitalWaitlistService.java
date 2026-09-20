package com.barbershop.service;

import com.barbershop.booking.AvailabilityService;
import com.barbershop.domain.*;
import com.barbershop.notification.NotificationDispatchService;
import com.barbershop.repository.*;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.settings.SettingsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
@Slf4j
public class DigitalWaitlistService {

    private static final int OFFER_EXPIRY_HOURS = 2;

    private final AppointmentRepository appointmentRepository;
    private final SlotWaitlistRepository slotWaitlistRepository;
    private final BranchRepository branchRepository;
    private final CustomerRepository customerRepository;
    private final ServiceRepository serviceRepository;
    private final BarberRepository barberRepository;
    private final NotificationDispatchService notificationDispatchService;
    private final DynamicPricingService dynamicPricingService;
    private final SettingsService settingsService;
    private final AvailabilityService availabilityService;

    @Data
    @Builder
    public static class WaitlistOffer {
        private UUID waitlistEntryId;
        private UUID branchId;
        private String branchName;
        private ZonedDateTime offeredStartTime;
        private ZonedDateTime offeredEndTime;
        private UUID barberId;
        private String barberName;
        private UUID serviceId;
        private String serviceName;
        private BigDecimal priceEtb;
        private BigDecimal depositEtb;
        private String status;
        private ZonedDateTime expiresAt;
    }

    @Data
    @Builder
    public static class WaitlistNotification {
        private UUID appointmentId;
        private UUID waitlistEntryId;
        private String branchName;
        private ZonedDateTime openedSlotTime;
        private String notifiedCustomerName;
        private String notifiedCustomerPhone;
        private String status;
    }

    @Data
    @Builder
    public static class JoinWaitlistRequest {
        private UUID branchId;
        private UUID customerId;
        private String customerName;
        private String customerPhone;
        private UUID serviceId;
        private UUID preferredBarberId;
    }

    @Transactional
    public SlotWaitlist joinWaitlist(JoinWaitlistRequest request) {
        Branch branch = branchRepository.findById(request.getBranchId())
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));

        SlotWaitlist entry = SlotWaitlist.builder()
                .branch(branch)
                .customerName(request.getCustomerName())
                .customerPhone(request.getCustomerPhone())
                .status("WAITING")
                .build();

        if (request.getCustomerId() != null) {
            entry.setCustomer(customerRepository.findById(request.getCustomerId()).orElse(null));
        }
        if (request.getServiceId() != null) {
            entry.setService(serviceRepository.findById(request.getServiceId()).orElse(null));
        }
        if (request.getPreferredBarberId() != null) {
            entry.setPreferredBarber(barberRepository.findById(request.getPreferredBarberId()).orElse(null));
        }

        return slotWaitlistRepository.save(entry);
    }

    /**
     * Called after an appointment is already marked CANCELLED.
     */
    @Transactional
    public WaitlistNotification notifyWaitlistForCancelledSlot(Appointment appointment) {
        SlotWaitlist next = findNextWaitlistEntry(appointment);

        if (next == null) {
            log.info("No waitlist entries for branch {}", appointment.getBranch().getName());
            return WaitlistNotification.builder()
                    .appointmentId(appointment.getId())
                    .branchName(appointment.getBranch().getName())
                    .openedSlotTime(appointment.getStartTime())
                    .status("NO_WAITLIST")
                    .build();
        }

        next.setStatus("OFFERED");
        next.setOfferedStartTime(appointment.getStartTime());
        next.setOfferedEndTime(appointment.getEndTime());
        next.setOfferedBarber(appointment.getBarber());
        next.setOfferedService(appointment.getService());
        next.setSourceAppointmentId(appointment.getId());
        next.setExpiresAt(ZonedDateTime.now().plusHours(OFFER_EXPIRY_HOURS));
        slotWaitlistRepository.save(next);

        String message = String.format(
                "A slot opened at %s on %s. Open the app to accept within %d hours.",
                appointment.getBranch().getName(),
                appointment.getStartTime().toLocalDate() + " " + appointment.getStartTime().toLocalTime(),
                OFFER_EXPIRY_HOURS);

        UUID customerId = next.getCustomer() != null ? next.getCustomer().getId() : null;
        notificationDispatchService.sendWaitlistOffer(next.getCustomerPhone(), message, customerId);

        return WaitlistNotification.builder()
                .appointmentId(appointment.getId())
                .waitlistEntryId(next.getId())
                .branchName(appointment.getBranch().getName())
                .openedSlotTime(appointment.getStartTime())
                .notifiedCustomerName(next.getCustomerName())
                .notifiedCustomerPhone(next.getCustomerPhone())
                .status("OFFERED")
                .build();
    }

    @Transactional(readOnly = true)
    public List<WaitlistOffer> listOffersForCustomer(UUID customerId) {
        return slotWaitlistRepository.findByCustomerIdAndStatusOrderByCreatedAtDesc(customerId, "OFFERED")
                .stream()
                .filter(entry -> entry.getExpiresAt() == null || entry.getExpiresAt().isAfter(ZonedDateTime.now()))
                .map(this::toOffer)
                .toList();
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public BookingService.BookingConfirmation acceptOffer(UUID waitlistEntryId, AuthenticatedUser user) {
        SlotWaitlist entry = slotWaitlistRepository.findById(waitlistEntryId)
                .orElseThrow(() -> new IllegalArgumentException("Waitlist entry not found"));

        assertCustomerOwnsEntry(user, entry);
        expireIfNeeded(entry);

        if (!"OFFERED".equals(entry.getStatus())) {
            throw new IllegalStateException("Offer is no longer available");
        }

        Barber barber = entry.getOfferedBarber();
        ServiceEntity service = entry.getOfferedService();
        if (barber == null || service == null || entry.getOfferedStartTime() == null) {
            throw new IllegalStateException("Offer is missing slot details");
        }
        BookingService.assertBarberAvailableForBooking(barber);

        ZonedDateTime start = entry.getOfferedStartTime();
        int duration = service.getDurationMinutes();
        ZonedDateTime end = start.plusMinutes(duration);

        availabilityService.validateBookableSlot(
                entry.getBranch().getId(),
                barber.getId(),
                start.toLocalDate(),
                start.toLocalTime(),
                end.toLocalTime()
        );

        int buffer = availabilityService.getBufferMinutesForBranch(entry.getBranch().getId());
        List<Appointment> conflicts = appointmentRepository.findConflictingAppointments(
                barber.getId(), start.minusMinutes(buffer), end.plusMinutes(buffer));
        if (!conflicts.isEmpty()) {
            entry.setStatus("EXPIRED");
            slotWaitlistRepository.save(entry);
            throw new IllegalStateException("Slot was taken by another customer");
        }

        Customer customer = entry.getCustomer();
        if (customer == null && user.getCustomerId() != null) {
            customer = customerRepository.findById(user.getCustomerId())
                    .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        }
        if (customer == null) {
            throw new IllegalStateException("Customer profile required to accept offer");
        }

        var quote = dynamicPricingService.calculatePrice(service.getId(), barber.getId(), start);
        UUID orgId = entry.getBranch().getOrganization().getId();
        BigDecimal deposit = calculateDeposit(orgId, quote.getFinalPriceEtb());
        boolean needsDeposit = deposit.compareTo(BigDecimal.ZERO) > 0;

        Appointment appointment = Appointment.builder()
                .branch(entry.getBranch())
                .barber(barber)
                .customer(customer)
                .service(service)
                .startTime(start)
                .endTime(end)
                .durationMinutes(duration)
                .quotedPriceEtb(quote.getFinalPriceEtb())
                .depositEtb(deposit)
                .depositPaid(false)
                .holdExpiresAt(needsDeposit
                        ? ZonedDateTime.now().plusMinutes(settingsService.getDepositHoldMinutes(orgId))
                        : null)
                .status(needsDeposit ? "PENDING_PAYMENT" : "BOOKED")
                .build();

        try {
            Appointment saved = appointmentRepository.saveAndFlush(appointment);
            entry.setStatus("BOOKED");
            slotWaitlistRepository.save(entry);
            return toBookingConfirmation(saved, quote.getFinalPriceEtb());
        } catch (DataIntegrityViolationException ex) {
            entry.setStatus("EXPIRED");
            slotWaitlistRepository.save(entry);
            throw new IllegalStateException("Slot was taken by another customer", ex);
        }
    }

    @Transactional
    public void declineOffer(UUID waitlistEntryId, AuthenticatedUser user) {
        SlotWaitlist entry = slotWaitlistRepository.findById(waitlistEntryId)
                .orElseThrow(() -> new IllegalArgumentException("Waitlist entry not found"));
        assertCustomerOwnsEntry(user, entry);
        entry.setStatus("DECLINED");
        slotWaitlistRepository.save(entry);
    }

    @Transactional
    public int expireStaleOffers() {
        List<SlotWaitlist> expired = slotWaitlistRepository.findByStatusAndExpiresAtBefore(
                "OFFERED", ZonedDateTime.now());
        for (SlotWaitlist entry : expired) {
            entry.setStatus("EXPIRED");
        }
        slotWaitlistRepository.saveAll(expired);
        return expired.size();
    }

    /** @deprecated Use booking cancel + notifyWaitlistForCancelledSlot */
    @Transactional
    public WaitlistNotification handleCancellation(UUID appointmentId) {
        Appointment appointment = appointmentRepository.findById(appointmentId)
                .orElseThrow(() -> new IllegalArgumentException("Appointment not found"));
        if (!"CANCELLED".equals(appointment.getStatus())) {
            appointment.setStatus("CANCELLED");
            appointmentRepository.save(appointment);
        }
        return notifyWaitlistForCancelledSlot(appointment);
    }

    private SlotWaitlist findNextWaitlistEntry(Appointment appointment) {
        UUID branchId = appointment.getBranch().getId();
        UUID serviceId = appointment.getService().getId();
        UUID barberId = appointment.getBarber().getId();

        return slotWaitlistRepository.findByBranchIdAndStatusOrderByCreatedAtAsc(branchId, "WAITING")
                .stream()
                .filter(entry -> entry.getService() == null || entry.getService().getId().equals(serviceId))
                .filter(entry -> entry.getPreferredBarber() == null
                        || entry.getPreferredBarber().getId().equals(barberId))
                .findFirst()
                .orElse(null);
    }

    private void assertCustomerOwnsEntry(AuthenticatedUser user, SlotWaitlist entry) {
        if (user == null || user.getCustomerId() == null) {
            throw new AccessDeniedException("Customer login required");
        }
        if (entry.getCustomer() != null && !entry.getCustomer().getId().equals(user.getCustomerId())) {
            throw new AccessDeniedException("Cannot accept another customer's offer");
        }
    }

    private void expireIfNeeded(SlotWaitlist entry) {
        if (entry.getExpiresAt() != null && entry.getExpiresAt().isBefore(ZonedDateTime.now())) {
            entry.setStatus("EXPIRED");
            slotWaitlistRepository.save(entry);
            throw new IllegalStateException("Offer expired");
        }
    }

    private BigDecimal calculateDeposit(UUID orgId, BigDecimal priceEtb) {
        BigDecimal pct = settingsService.getBookingDepositPercent(orgId);
        if (pct.compareTo(BigDecimal.ZERO) <= 0 || priceEtb == null) {
            return BigDecimal.ZERO;
        }
        return priceEtb.multiply(pct)
                .divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP);
    }

    private WaitlistOffer toOffer(SlotWaitlist entry) {
        ServiceEntity service = entry.getOfferedService() != null ? entry.getOfferedService() : entry.getService();
        Barber barber = entry.getOfferedBarber() != null ? entry.getOfferedBarber() : entry.getPreferredBarber();
        BigDecimal price = service != null && entry.getOfferedStartTime() != null && barber != null
                ? dynamicPricingService.calculatePrice(
                        service.getId(), barber.getId(), entry.getOfferedStartTime()).getFinalPriceEtb()
                : BigDecimal.ZERO;
        UUID orgId = entry.getBranch().getOrganization() != null
                ? entry.getBranch().getOrganization().getId() : null;

        return WaitlistOffer.builder()
                .waitlistEntryId(entry.getId())
                .branchId(entry.getBranch().getId())
                .branchName(entry.getBranch().getName())
                .offeredStartTime(entry.getOfferedStartTime())
                .offeredEndTime(entry.getOfferedEndTime())
                .barberId(barber != null ? barber.getId() : null)
                .barberName(barber != null ? barber.getFullName() : null)
                .serviceId(service != null ? service.getId() : null)
                .serviceName(service != null ? service.getName() : null)
                .priceEtb(price)
                .depositEtb(orgId != null ? calculateDeposit(orgId, price) : BigDecimal.ZERO)
                .status(entry.getStatus())
                .expiresAt(entry.getExpiresAt())
                .build();
    }

    private BookingService.BookingConfirmation toBookingConfirmation(Appointment appointment, BigDecimal priceEtb) {
        return BookingService.BookingConfirmation.builder()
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
                .priceEtb(priceEtb)
                .depositEtb(appointment.getDepositEtb())
                .depositPaid(Boolean.TRUE.equals(appointment.getDepositPaid()))
                .requiresPayment("PENDING_PAYMENT".equals(appointment.getStatus()))
                .holdExpiresAt(appointment.getHoldExpiresAt())
                .durationMinutes(appointment.getDurationMinutes())
                .build();
    }
}
