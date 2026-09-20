package com.barbershop.crm;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/crm")
@RequiredArgsConstructor
public class CrmController {

    private final CrmAnalyticsService crmAnalyticsService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping("/customers")
    public ResponseEntity<List<CrmAnalyticsService.CustomerProfile>> listCustomers() {
        AuthenticatedUser user = requireCrmAccess();
        return ResponseEntity.ok(crmAnalyticsService.listCustomers(user));
    }

    @GetMapping("/customers/{customerId}")
    public ResponseEntity<CrmAnalyticsService.CustomerProfile> getCustomer(@PathVariable UUID customerId) {
        AuthenticatedUser user = requireCrmAccess();
        return ResponseEntity.ok(crmAnalyticsService.getCustomerProfile(user, customerId));
    }

    @GetMapping("/segments")
    public ResponseEntity<List<CrmAnalyticsService.SegmentSummary>> getSegments() {
        AuthenticatedUser user = requireCrmAccess();
        return ResponseEntity.ok(crmAnalyticsService.getSegments(user));
    }

    @GetMapping("/segments/{segment}/customers")
    public ResponseEntity<List<CrmAnalyticsService.CustomerProfile>> customersInSegment(
            @PathVariable String segment) {
        AuthenticatedUser user = requireCrmAccess();
        return ResponseEntity.ok(crmAnalyticsService.listCustomersInSegment(user, segment));
    }

    private AuthenticatedUser requireCrmAccess() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "crm.view");
        return user;
    }
}
