package com.barbershop.controller;

import com.barbershop.domain.WalkinQueue;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.queue.QueueSnapshotDto;
import com.barbershop.service.QueueService;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/queue")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class QueueController {

    private final QueueService queueService;
    private final TenantAccessService tenantAccessService;

    @Data
    public static class JoinQueueRequest {
        private UUID branchId;
        private UUID barberId;
        private String customerName;
        private String customerPhone;
        private Integer serviceDurationMinutes;
        private Integer priority;
    }

    @Data
    public static class UpdateQueueStatusRequest {
        private String status;
        /** Optimistic lock token from the last snapshot / ticket version. */
        private Long expectedVersion;
    }

    @PostMapping("/join")
    public ResponseEntity<WalkinQueue> joinQueue(@RequestBody JoinQueueRequest request) {
        WalkinQueue queueItem = queueService.joinQueue(
                request.getBranchId(),
                request.getBarberId(),
                request.getCustomerName(),
                request.getCustomerPhone(),
                request.getServiceDurationMinutes(),
                request.getPriority() != null ? request.getPriority() : 0
        );
        return ResponseEntity.ok(queueItem);
    }

    @PatchMapping("/{queueId}/status")
    @PreAuthorize("hasAnyAuthority('BARBER', 'ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER', 'CASHIER')")
    public ResponseEntity<WalkinQueue> updateStatus(
            @PathVariable UUID queueId,
            @RequestBody UpdateQueueStatusRequest request) {
        tenantAccessService.requireQueueItemAccess(SecurityUtils.requireAuthenticated(), queueId);
        WalkinQueue updated = queueService.updateStatus(
                queueId, request.getStatus(), request.getExpectedVersion());
        return ResponseEntity.ok(updated);
    }

    @PostMapping("/{queueId}/leave")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<WalkinQueue> leaveQueue(@PathVariable UUID queueId) {
        var user = SecurityUtils.requireAuthenticated();
        WalkinQueue updated = queueService.leaveQueueAsCustomer(queueId, user.getCustomerId(), user.getRole());
        return ResponseEntity.ok(updated);
    }

    /** Authoritative list from Postgres (always). */
    @GetMapping("/active/{branchId}")
    public ResponseEntity<List<WalkinQueue>> getActiveQueue(@PathVariable UUID branchId) {
        return ResponseEntity.ok(queueService.getActiveQueue(branchId));
    }

    /**
     * Snapshot for client resync after WebSocket disconnect.
     * Uses Redis when warm; rebuilds from Postgres on miss / Redis down.
     */
    @GetMapping("/snapshot/{branchId}")
    public ResponseEntity<QueueSnapshotDto> getSnapshot(@PathVariable UUID branchId) {
        return ResponseEntity.ok(queueService.getSnapshot(branchId));
    }
}
