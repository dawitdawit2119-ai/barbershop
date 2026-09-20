package com.barbershop.controller;

import com.barbershop.service.BranchDiscoveryService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/discovery")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class DiscoveryController {

    private final BranchDiscoveryService branchDiscoveryService;

    @GetMapping("/branches")
    public ResponseEntity<List<BranchDiscoveryService.BranchDiscoveryItem>> discover(
            @RequestParam(required = false) BigDecimal lat,
            @RequestParam(required = false) BigDecimal lng,
            @RequestParam(required = false) Double maxDistanceKm,
            @RequestParam(required = false) String search) {
        return ResponseEntity.ok(branchDiscoveryService.discoverBranches(lat, lng, maxDistanceKm, search));
    }

    @GetMapping("/branches/{branchId}/qr")
    public ResponseEntity<BranchDiscoveryService.BranchDiscoveryItem> qrInfo(@PathVariable UUID branchId) {
        return ResponseEntity.ok(branchDiscoveryService.getBranchQrInfo(branchId));
    }
}
