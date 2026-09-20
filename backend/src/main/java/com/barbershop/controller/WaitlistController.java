package com.barbershop.controller;

import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.BookingService;
import com.barbershop.service.DigitalWaitlistService;
import com.barbershop.service.DynamicPricingService;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/features")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class WaitlistController {

    private final DigitalWaitlistService digitalWaitlistService;
    private final DynamicPricingService dynamicPricingService;

    @PostMapping("/waitlist/join")
    public ResponseEntity<DigitalWaitlistService.WaitlistNotification> joinWaitlist(
            @RequestBody DigitalWaitlistService.JoinWaitlistRequest request) {
        var entry = digitalWaitlistService.joinWaitlist(request);
        return ResponseEntity.ok(DigitalWaitlistService.WaitlistNotification.builder()
                .waitlistEntryId(entry.getId())
                .notifiedCustomerName(entry.getCustomerName())
                .notifiedCustomerPhone(entry.getCustomerPhone())
                .status(entry.getStatus())
                .build());
    }

    @GetMapping("/waitlist/my-offers")
    public ResponseEntity<List<DigitalWaitlistService.WaitlistOffer>> myOffers(
            @AuthenticationPrincipal AuthenticatedUser user) {
        if (user == null || user.getCustomerId() == null) {
            return ResponseEntity.status(401).build();
        }
        return ResponseEntity.ok(digitalWaitlistService.listOffersForCustomer(user.getCustomerId()));
    }

    @PostMapping("/waitlist/{waitlistEntryId}/accept")
    public ResponseEntity<BookingService.BookingConfirmation> acceptOffer(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID waitlistEntryId) {
        if (user == null) {
            return ResponseEntity.status(401).build();
        }
        return ResponseEntity.ok(digitalWaitlistService.acceptOffer(waitlistEntryId, user));
    }

    @PostMapping("/waitlist/{waitlistEntryId}/decline")
    public ResponseEntity<Void> declineOffer(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID waitlistEntryId) {
        if (user == null) {
            return ResponseEntity.status(401).build();
        }
        digitalWaitlistService.declineOffer(waitlistEntryId, user);
        return ResponseEntity.noContent().build();
    }

    /** Legacy: cancels appointment and notifies waitlist (prefer DELETE /booking/{id}). */
    @PostMapping("/waitlist/cancel/{appointmentId}")
    public ResponseEntity<DigitalWaitlistService.WaitlistNotification> handleCancellation(
            @PathVariable UUID appointmentId) {
        return ResponseEntity.ok(digitalWaitlistService.handleCancellation(appointmentId));
    }

    @GetMapping("/pricing/quote")
    public ResponseEntity<DynamicPricingService.PriceQuote> getPricingQuote(
            @RequestParam UUID serviceId,
            @RequestParam(required = false) UUID barberId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime bookingTime) {
        DynamicPricingService.PriceQuote quote = dynamicPricingService.calculatePrice(serviceId, barberId, bookingTime);
        return ResponseEntity.ok(quote);
    }
}
