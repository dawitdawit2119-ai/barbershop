package com.barbershop.controller;

import com.barbershop.service.LiveShopService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/liveshop")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class LiveShopController {

    private final LiveShopService liveShopService;

    @GetMapping("/{branchId}")
    public ResponseEntity<LiveShopService.LiveShopStatus> getLiveShopStatus(@PathVariable UUID branchId) {
        LiveShopService.LiveShopStatus status = liveShopService.getLiveShopStatus(branchId);
        return ResponseEntity.ok(status);
    }
}
