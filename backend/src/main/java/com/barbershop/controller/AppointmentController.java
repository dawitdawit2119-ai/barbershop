package com.barbershop.controller;

import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.payment.TenderLine;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.AppointmentService;
import com.barbershop.service.ServiceCompletionService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/appointments")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class AppointmentController {

    private final AppointmentService appointmentService;
    private final ServiceCompletionService serviceCompletionService;
    private final TenantAccessService tenantAccessService;

    @Data
    public static class UpdateStatusRequest {
        private String status;
    }

    @GetMapping("/customer/upcoming")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<List<AppointmentService.AppointmentSummary>> getCustomerUpcoming(
            @AuthenticationPrincipal AuthenticatedUser user) {
        if (user == null || user.getCustomerId() == null) {
            return ResponseEntity.ok(List.of());
        }
        tenantAccessService.requireCustomerDataAccess(user, user.getCustomerId());
        return ResponseEntity.ok(appointmentService.getUpcomingAppointments(user.getCustomerId()));
    }

    @GetMapping("/barber/{barberId}/today")
    @PreAuthorize("hasAnyAuthority('BARBER', 'ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER')")
    public ResponseEntity<List<AppointmentService.AppointmentSummary>> getBarberTodayAppointments(
            @PathVariable UUID barberId) {
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        return ResponseEntity.ok(appointmentService.getBarberTodayAppointments(barberId));
    }

    @GetMapping("/barber/{barberId}/next")
    @PreAuthorize("hasAnyAuthority('BARBER', 'ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER')")
    public ResponseEntity<AppointmentService.AppointmentSummary> getNextAppointment(
            @PathVariable UUID barberId) {
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        AppointmentService.AppointmentSummary next = appointmentService.getNextAppointment(barberId);
        if (next == null) {
            return ResponseEntity.noContent().build();
        }
        return ResponseEntity.ok(next);
    }

    @PatchMapping("/{appointmentId}/status")
    @PreAuthorize("hasAnyAuthority('BARBER', 'ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER')")
    public ResponseEntity<AppointmentService.AppointmentSummary> updateStatus(
            @PathVariable UUID appointmentId,
            @RequestBody UpdateStatusRequest request) {
        tenantAccessService.requireAppointmentAccess(SecurityUtils.requireAuthenticated(), appointmentId);
        return ResponseEntity.ok(appointmentService.updateStatus(appointmentId, request.getStatus()));
    }

    @Data
    public static class RescheduleRequest {
        private UUID barberId;
        @org.springframework.format.annotation.DateTimeFormat(iso = org.springframework.format.annotation.DateTimeFormat.ISO.DATE_TIME)
        private java.time.ZonedDateTime startTime;
    }

    @PatchMapping("/{appointmentId}/reschedule")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER', 'CUSTOMER')")
    public ResponseEntity<AppointmentService.AppointmentSummary> reschedule(
            @PathVariable UUID appointmentId,
            @RequestBody RescheduleRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        tenantAccessService.requireAppointmentAccess(user, appointmentId);
        return ResponseEntity.ok(appointmentService.reschedule(
                appointmentId, request.getBarberId(), request.getStartTime(), user));
    }

    @Data
    public static class ChangeServiceRequest {
        private UUID serviceId;
        private BigDecimal expectedPriceEtb;
    }

    @PatchMapping("/{appointmentId}/service")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER', 'CUSTOMER')")
    public ResponseEntity<AppointmentService.AppointmentSummary> changeService(
            @PathVariable UUID appointmentId,
            @RequestBody ChangeServiceRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        tenantAccessService.requireAppointmentAccess(user, appointmentId);
        return ResponseEntity.ok(appointmentService.changeService(
                appointmentId, request.getServiceId(), request.getExpectedPriceEtb(), user));
    }

    @Data
    public static class CompleteServiceRequest {
        private String paymentMethod;
        private List<TenderLine> tenders;
        private BigDecimal discount;
        private BigDecimal tip;
        private Integer loyaltyPointsToRedeem;
        private String guardSides;
        private String neckline;
        private String beardNotes;
        private String customNotes;
    }

    @PostMapping("/{appointmentId}/complete")
    @PreAuthorize("hasAnyAuthority('BARBER', 'ADMIN', 'OWNER', 'RECEPTIONIST', 'CASHIER', 'BRANCH_MANAGER')")
    public ResponseEntity<ServiceCompletionService.CompleteServiceResult> completeService(
            @PathVariable UUID appointmentId,
            @RequestBody CompleteServiceRequest request) {
        tenantAccessService.requireAppointmentAccess(SecurityUtils.requireAuthenticated(), appointmentId);
        ServiceCompletionService.CompleteServiceRequest serviceRequest =
                ServiceCompletionService.CompleteServiceRequest.builder()
                        .paymentMethod(request.getPaymentMethod())
                        .tenders(request.getTenders())
                        .discount(request.getDiscount())
                        .tip(request.getTip())
                        .loyaltyPointsToRedeem(request.getLoyaltyPointsToRedeem())
                        .guardSides(request.getGuardSides())
                        .neckline(request.getNeckline())
                        .beardNotes(request.getBeardNotes())
                        .customNotes(request.getCustomNotes())
                        .build();
        return ResponseEntity.ok(serviceCompletionService.completeAppointment(appointmentId, serviceRequest));
    }
}
