package com.barbershop.controller;

import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.LoyaltyService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/loyalty")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class LoyaltyController {

    private final LoyaltyService loyaltyService;

    @GetMapping("/customer/{customerId}")
    public ResponseEntity<List<LoyaltyService.LoyaltySummary>> getCustomerLoyalty(@PathVariable UUID customerId) {
        return ResponseEntity.ok(loyaltyService.getCustomerLoyalty(customerId));
    }

    @GetMapping("/me")
    public ResponseEntity<List<LoyaltyService.LoyaltySummary>> getMyLoyalty(
            @AuthenticationPrincipal AuthenticatedUser user) {
        if (user == null || user.getCustomerId() == null) {
            return ResponseEntity.badRequest().build();
        }
        return ResponseEntity.ok(loyaltyService.getCustomerLoyalty(user.getCustomerId()));
    }

    @Data
    public static class RedeemRequest {
        private UUID barberId;
        private int pointsToRedeem;
    }

    @PostMapping("/redeem")
    public ResponseEntity<LoyaltyService.RedemptionResult> redeem(
            @AuthenticationPrincipal AuthenticatedUser user,
            @RequestBody RedeemRequest request) {
        if (user == null || user.getCustomerId() == null) {
            return ResponseEntity.badRequest().build();
        }
        return ResponseEntity.ok(loyaltyService.redeemPoints(
                user.getCustomerId(), request.getBarberId(), request.getPointsToRedeem()));
    }
}
