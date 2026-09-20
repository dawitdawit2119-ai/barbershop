package com.barbershop.controller;

import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.MembershipService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/memberships")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class MembershipController {

    private final MembershipService membershipService;

    @GetMapping("/plans")
    public ResponseEntity<List<MembershipService.MembershipPlan>> listPlans() {
        return ResponseEntity.ok(membershipService.listActivePlans());
    }

    @GetMapping("/me")
    public ResponseEntity<MembershipService.CustomerMembershipSummary> getMyMembership(
            @AuthenticationPrincipal AuthenticatedUser user) {
        if (user == null || user.getCustomerId() == null) {
            return ResponseEntity.badRequest().build();
        }
        MembershipService.CustomerMembershipSummary membership =
                membershipService.getActiveMembership(user.getCustomerId());
        if (membership == null) {
            return ResponseEntity.noContent().build();
        }
        return ResponseEntity.ok(membership);
    }

    @PostMapping("/subscribe")
    public ResponseEntity<MembershipService.CustomerMembershipSummary> subscribe(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody SubscribeRequest request) {
        if (user == null || user.getCustomerId() == null) {
            return ResponseEntity.badRequest().build();
        }
        return ResponseEntity.ok(membershipService.subscribe(user.getCustomerId(), request.getMembershipId()));
    }

    @PostMapping("/renew")
    public ResponseEntity<MembershipService.CustomerMembershipSummary> renew(
            @AuthenticationPrincipal AuthenticatedUser user) {
        if (user == null || user.getCustomerId() == null) {
            return ResponseEntity.badRequest().build();
        }
        return ResponseEntity.ok(membershipService.renew(user.getCustomerId()));
    }

    @Data
    public static class SubscribeRequest {
        private UUID membershipId;
    }
}
