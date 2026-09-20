package com.barbershop.controller;

import com.barbershop.security.AuthenticatedUser;
import com.barbershop.service.BranchOverviewService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/branches")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class BranchController {

    private final BranchOverviewService branchOverviewService;

    @GetMapping("/overview")
    public ResponseEntity<BranchOverviewService.OrganizationOverview> getOrganizationOverview(
            @AuthenticationPrincipal AuthenticatedUser user) {
        return ResponseEntity.ok(branchOverviewService.getOrganizationOverview(user.getOrganizationId()));
    }
}
