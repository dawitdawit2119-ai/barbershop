package com.barbershop.controller;

import com.barbershop.service.InventoryQueryService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/inventory")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class InventoryController {

    private final InventoryQueryService inventoryQueryService;

    @GetMapping("/branch/{branchId}")
    public ResponseEntity<List<InventoryQueryService.InventoryItemSummary>> getBranchInventory(
            @PathVariable UUID branchId) {
        return ResponseEntity.ok(inventoryQueryService.getBranchInventory(branchId));
    }
}
