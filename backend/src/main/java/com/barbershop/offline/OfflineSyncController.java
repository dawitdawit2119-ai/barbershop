package com.barbershop.offline;

import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/offline")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class OfflineSyncController {

    private final OfflineSyncService offlineSyncService;

    /** Idempotent single mutation. Same operationId always returns the first result. */
    @PostMapping("/operations")
    public ResponseEntity<OfflineSyncService.OfflineOperationResponse> apply(
            @RequestBody OfflineSyncService.OfflineOperationRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        return ResponseEntity.ok(offlineSyncService.apply(user, request));
    }

    /** Batch replay — each item is independently idempotent. */
    @PostMapping("/operations/batch")
    public ResponseEntity<List<OfflineSyncService.OfflineOperationResponse>> applyBatch(
            @RequestBody List<OfflineSyncService.OfflineOperationRequest> requests) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        return ResponseEntity.ok(offlineSyncService.applyBatch(user, requests));
    }
}
