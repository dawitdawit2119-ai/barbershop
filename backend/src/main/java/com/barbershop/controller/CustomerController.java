package com.barbershop.controller;

import com.barbershop.domain.Customer;
import com.barbershop.domain.HaircutHistory;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.service.CustomerService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/customers")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class CustomerController {

    private final CustomerService customerService;
    private final TenantAccessService tenantAccessService;

    @Data
    public static class AddHaircutHistoryRequest {
        private UUID customerId;
        private UUID barberId;
        private String serviceName;
        private String guardSides;
        private String neckline;
        private String beardNotes;
        private String customNotes;
        private List<String> photoUrls;
    }

    @Data
    public static class UpdateCustomerProfileRequest {
        private String fullName;
        private String phone;
        private String preferredPayment;
    }

    @Data
    public static class LookupOrCreateCustomerRequest {
        private String fullName;
        private String phone;
        private String preferredPayment;
    }

    @GetMapping("/lookup")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER')")
    public ResponseEntity<Customer> lookupByPhone(@RequestParam String phone) {
        SecurityUtils.requireAuthenticated();
        return customerService.findByPhone(phone)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @PostMapping("/lookup-or-create")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER', 'BARBER')")
    public ResponseEntity<Customer> lookupOrCreate(@RequestBody LookupOrCreateCustomerRequest request) {
        SecurityUtils.requireAuthenticated();
        return ResponseEntity.ok(customerService.findOrCreateByPhone(
                request.getPhone(),
                request.getFullName(),
                request.getPreferredPayment()));
    }

    @GetMapping("/{customerId}")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Customer> getCustomerProfile(@PathVariable UUID customerId) {
        tenantAccessService.requireCustomerDataAccess(SecurityUtils.requireAuthenticated(), customerId);
        return customerService.getCustomerProfile(customerId)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @PatchMapping("/{customerId}")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Customer> updateCustomerProfile(
            @PathVariable UUID customerId,
            @RequestBody UpdateCustomerProfileRequest request) {
        tenantAccessService.requireCustomerDataAccess(SecurityUtils.requireAuthenticated(), customerId);
        Customer updated = customerService.updateCustomerProfile(
                customerId,
                request.getFullName(),
                request.getPhone(),
                request.getPreferredPayment());
        return ResponseEntity.ok(updated);
    }

    @GetMapping("/{customerId}/history")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<List<HaircutHistory>> getHaircutHistory(@PathVariable UUID customerId) {
        tenantAccessService.requireCustomerDataAccess(SecurityUtils.requireAuthenticated(), customerId);
        return ResponseEntity.ok(customerService.getHaircutHistory(customerId));
    }

    @GetMapping("/{customerId}/last-cut")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<HaircutHistory> getLastHaircut(@PathVariable UUID customerId) {
        tenantAccessService.requireCustomerDataAccess(SecurityUtils.requireAuthenticated(), customerId);
        return customerService.getLastHaircut(customerId)
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    @PostMapping("/history")
    @PreAuthorize("hasAnyAuthority('BARBER', 'ADMIN', 'OWNER', 'RECEPTIONIST')")
    public ResponseEntity<HaircutHistory> addHaircutRecord(@RequestBody AddHaircutHistoryRequest request) {
        tenantAccessService.requireCustomerDataAccess(SecurityUtils.requireAuthenticated(), request.getCustomerId());
        if (request.getBarberId() != null) {
            tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), request.getBarberId());
        }
        HaircutHistory record = customerService.addHaircutRecord(
                request.getCustomerId(),
                request.getBarberId(),
                request.getServiceName(),
                request.getGuardSides(),
                request.getNeckline(),
                request.getBeardNotes(),
                request.getCustomNotes(),
                request.getPhotoUrls()
        );
        return ResponseEntity.ok(record);
    }
}
