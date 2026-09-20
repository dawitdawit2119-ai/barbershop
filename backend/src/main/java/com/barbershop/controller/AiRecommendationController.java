package com.barbershop.controller;

import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.AiStyleRecommendationService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/recommendations")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class AiRecommendationController {

    private final AiStyleRecommendationService styleRecommendationService;
    private final TenantAccessService tenantAccessService;

    @GetMapping("/styles")
    public ResponseEntity<List<AiStyleRecommendationService.StyleRecommendation>> getStyleRecommendations(
            @RequestParam(required = false) String faceShape,
            @RequestParam(required = false) UUID customerId) {
        if (customerId != null) {
            AuthenticatedUser user = SecurityUtils.requireAuthenticated();
            tenantAccessService.requireCustomerDataAccess(user, customerId);
            return ResponseEntity.ok(styleRecommendationService.getRecommendedStylesForCustomer(customerId));
        }
        return ResponseEntity.ok(styleRecommendationService.getRecommendedStyles(
                faceShape != null ? faceShape : "oval"));
    }

    @GetMapping("/passport/{customerId}")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<AiStyleRecommendationService.PassportProfile> getPassport(@PathVariable UUID customerId) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        tenantAccessService.requireCustomerDataAccess(user, customerId);
        return ResponseEntity.ok(styleRecommendationService.getPassport(customerId));
    }

    @PutMapping("/passport/{customerId}")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<AiStyleRecommendationService.PassportProfile> updatePassport(
            @PathVariable UUID customerId,
            @RequestBody AiStyleRecommendationService.PassportUpdateRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        tenantAccessService.requireCustomerDataAccess(user, customerId);
        return ResponseEntity.ok(styleRecommendationService.updatePassport(customerId, request));
    }

    @PostMapping("/history/{historyId}/photos")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<AiStyleRecommendationService.HistoryItem> attachPhotos(
            @PathVariable UUID historyId,
            @RequestBody Map<String, List<String>> body) {
        SecurityUtils.requireAuthenticated();
        List<String> urls = body.getOrDefault("photoUrls", List.of());
        return ResponseEntity.ok(styleRecommendationService.attachPhotos(historyId, urls));
    }
}
