package com.barbershop.controller;

import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.BookingCatalogService;
import com.barbershop.service.BookingService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/booking")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class BookingController {

    private final BookingService bookingService;
    private final BookingCatalogService bookingCatalogService;

    @Data
    public static class CreateBookingRequest {
        private UUID branchId;
        private UUID barberId;
        private UUID customerId;
        private UUID serviceId;
        @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME)
        private ZonedDateTime startTime;
        private String notes;
        /** Optional quote from GET pricing — rejected if live price drifted. */
        private java.math.BigDecimal expectedPriceEtb;
    }

    @GetMapping("/branches")
    public ResponseEntity<List<BookingCatalogService.BranchOption>> listBranches() {
        return ResponseEntity.ok(bookingCatalogService.listActiveBranches());
    }

    @GetMapping("/catalog/{branchId}")
    public ResponseEntity<BookingCatalogService.BranchCatalog> getCatalog(@PathVariable UUID branchId) {
        return ResponseEntity.ok(bookingCatalogService.getBranchCatalog(branchId));
    }

    @GetMapping("/slots")
    public ResponseEntity<List<ZonedDateTime>> getAvailableSlots(
            @RequestParam UUID barberId,
            @RequestParam(required = false) UUID serviceId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime date) {
        ZonedDateTime targetDate = date != null ? date : ZonedDateTime.now();
        return ResponseEntity.ok(bookingService.getAvailableSlots(barberId, serviceId, targetDate));
    }

    @GetMapping("/fastest")
    public ResponseEntity<BookingService.FastestSlotOption> getFastestAvailable(
            @RequestParam UUID branchId,
            @RequestParam UUID serviceId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime date) {
        BookingService.FastestSlotOption fastest = bookingService.findFastestAvailable(branchId, serviceId, date);
        if (fastest == null) {
            return ResponseEntity.noContent().build();
        }
        return ResponseEntity.ok(fastest);
    }

    @GetMapping("/ranked")
    public ResponseEntity<List<BookingService.FastestSlotOption>> getRankedSlots(
            @RequestParam UUID branchId,
            @RequestParam UUID serviceId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime date,
            @RequestParam(defaultValue = "5") int limit) {
        return ResponseEntity.ok(bookingService.rankAvailableSlots(branchId, serviceId, date, limit));
    }

    @PostMapping
    public ResponseEntity<BookingService.BookingConfirmation> createBooking(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody CreateBookingRequest request) {
        UUID customerId = resolveCustomerId(user, request.getCustomerId());

        BookingService.BookingConfirmation confirmation = bookingService.createAppointment(
                request.getBranchId(),
                request.getBarberId(),
                customerId,
                request.getServiceId(),
                request.getStartTime(),
                request.getNotes(),
                request.getExpectedPriceEtb()
        );
        return ResponseEntity.ok(confirmation);
    }

    @GetMapping("/{appointmentId}/status")
    public ResponseEntity<BookingService.BookingConfirmation> bookingStatus(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID appointmentId) {
        if (user == null) {
            return ResponseEntity.status(401).build();
        }
        return ResponseEntity.ok(bookingService.getBookingStatus(appointmentId, user));
    }

    @DeleteMapping("/{appointmentId}")
    public ResponseEntity<BookingService.BookingConfirmation> cancelBooking(
            @AuthenticationPrincipal AuthenticatedUser user,
            @PathVariable UUID appointmentId) {
        if (user == null) {
            return ResponseEntity.status(401).build();
        }
        return ResponseEntity.ok(bookingService.cancelAppointment(appointmentId, user));
    }

    private UUID resolveCustomerId(AuthenticatedUser user, UUID requestedCustomerId) {
        if (user != null && "CUSTOMER".equals(user.getRole())) {
            if (user.getCustomerId() == null) {
                throw new IllegalStateException("Customer profile not linked to this account");
            }
            return user.getCustomerId();
        }
        if (requestedCustomerId == null) {
            throw new IllegalArgumentException("customerId is required");
        }
        return requestedCustomerId;
    }
}
