package com.barbershop.controller;

import com.barbershop.service.StaffEconomicsService;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.ZonedDateTime;
import java.util.UUID;

@RestController
@RequestMapping("/staff")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class StaffController {

    private final StaffEconomicsService staffEconomicsService;

    @GetMapping("/{barberId}/payout")
    public ResponseEntity<StaffEconomicsService.StaffPayoutReport> getPayout(
            @PathVariable UUID barberId,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime start,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) ZonedDateTime end) {
        StaffEconomicsService.StaffPayoutReport report = staffEconomicsService.calculatePayout(barberId, start, end);
        return ResponseEntity.ok(report);
    }
}
