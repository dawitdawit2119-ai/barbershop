package com.barbershop.audit;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/audit")
@RequiredArgsConstructor
public class AuditController {

    private final AuditLogRepository auditLogRepository;
    private final ErpPermissionService erpPermissionService;

    @Data
    @Builder
    public static class AuditLogDto {
        private UUID id;
        private String userEmail;
        private String action;
        private String entityName;
        private String entityId;
        private String oldValues;
        private String newValues;
        private ZonedDateTime createdAt;
    }

    @GetMapping("/logs")
    public ResponseEntity<List<AuditLogDto>> recentLogs() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "audit.view");

        List<AuditLogDto> logs = auditLogRepository.findTop50ByOrderByCreatedAtDesc().stream()
                .map(entry -> AuditLogDto.builder()
                        .id(entry.getId())
                        .userEmail(entry.getUserEmail())
                        .action(entry.getAction())
                        .entityName(entry.getEntityName())
                        .entityId(entry.getEntityId())
                        .oldValues(entry.getOldValues())
                        .newValues(entry.getNewValues())
                        .createdAt(entry.getCreatedAt())
                        .build())
                .toList();

        return ResponseEntity.ok(logs);
    }
}
