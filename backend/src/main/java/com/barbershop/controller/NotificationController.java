package com.barbershop.controller;

import com.barbershop.domain.Customer;
import com.barbershop.domain.NotificationLog;
import com.barbershop.erp.ErpPermissionService;
import com.barbershop.identity.User;
import com.barbershop.identity.UserRepository;
import com.barbershop.notification.DevicePushToken;
import com.barbershop.notification.DevicePushTokenRepository;
import com.barbershop.notification.NotificationDispatchService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.NotificationLogRepository;
import com.barbershop.security.AuthenticatedUser;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;



import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/notifications")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class NotificationController {

    private final NotificationLogRepository notificationLogRepository;
    private final NotificationDispatchService notificationDispatchService;
    private final CustomerRepository customerRepository;
    private final ErpPermissionService erpPermissionService;
    private final DevicePushTokenRepository devicePushTokenRepository;
    private final UserRepository userRepository;

    @Data
    public static class SendNotificationRequest {
        private UUID customerId;
        private String phone;
        private String message;
        private String messageType;
        private String channel;
    }

    @Data
    public static class DeviceTokenRequest {
        private String token;
        private String platform;
    }

    @Data
    @Builder
    public static class DeviceTokenResponse {
        private UUID id;
        private String token;
        private String platform;
        private ZonedDateTime updatedAt;
    }

    @GetMapping("/logs")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER')")
    public ResponseEntity<List<NotificationLog>> recentLogs() {
        return ResponseEntity.ok(notificationLogRepository.findAll()
                .stream()
                .sorted((a, b) -> b.getSentAt().compareTo(a.getSentAt()))
                .limit(50)
                .toList());
    }

    @GetMapping("/mine")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<List<NotificationLog>> myNotifications() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        if (user.getCustomerId() != null) {
            return ResponseEntity.ok(
                    notificationLogRepository.findTop50ByCustomerIdOrderBySentAtDesc(user.getCustomerId()));
        }
        return ResponseEntity.ok(List.of());
    }

    @PostMapping("/device-token")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<DeviceTokenResponse> registerDeviceToken(@RequestBody DeviceTokenRequest request) {
        AuthenticatedUser auth = SecurityUtils.requireAuthenticated();
        if (request.getToken() == null || request.getToken().isBlank()) {
            throw new IllegalArgumentException("token is required");
        }
        if (request.getPlatform() == null || request.getPlatform().isBlank()) {
            throw new IllegalArgumentException("platform is required");
        }

        User user = userRepository.findById(auth.getUserId())
                .orElseThrow(() -> new IllegalArgumentException("User not found"));

        DevicePushToken entity = devicePushTokenRepository.findByToken(request.getToken().trim())
                .orElseGet(() -> DevicePushToken.builder()
                        .token(request.getToken().trim())
                        .build());
        entity.setUser(user);
        entity.setPlatform(request.getPlatform().trim().toUpperCase());
        entity.setUpdatedAt(ZonedDateTime.now());
        DevicePushToken saved = devicePushTokenRepository.save(entity);

        return ResponseEntity.ok(DeviceTokenResponse.builder()
                .id(saved.getId())
                .token(saved.getToken())
                .platform(saved.getPlatform())
                .updatedAt(saved.getUpdatedAt())
                .build());
    }

    @DeleteMapping("/device-token")
    @PreAuthorize("isAuthenticated()")
    @Transactional
    public ResponseEntity<Void> deleteDeviceToken(

            @RequestParam(required = false) String token) {
        AuthenticatedUser auth = SecurityUtils.requireAuthenticated();
        if (token != null && !token.isBlank()) {
            devicePushTokenRepository.deleteByUserIdAndToken(auth.getUserId(), token.trim());
        } else {
            devicePushTokenRepository.deleteByUserId(auth.getUserId());
        }
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/send")
    @PreAuthorize("hasAnyAuthority('ADMIN', 'OWNER', 'RECEPTIONIST', 'BRANCH_MANAGER')")
    public ResponseEntity<NotificationLog> send(@RequestBody SendNotificationRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "notifications.send");

        if (request.getMessage() == null || request.getMessage().isBlank()) {
            throw new IllegalArgumentException("Message is required");
        }

        String phone = request.getPhone();
        UUID customerId = request.getCustomerId();
        if (customerId != null) {
            Customer customer = customerRepository.findById(customerId)
                    .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
            if (phone == null || phone.isBlank()) {
                phone = customer.getPhone();
            }
        }
        if (phone == null || phone.isBlank()) {
            throw new IllegalArgumentException("Phone or customerId is required");
        }

        String channel = request.getChannel() != null ? request.getChannel() : "SMS";
        String type = request.getMessageType() != null ? request.getMessageType() : "STAFF_MESSAGE";
        NotificationLog log = notificationDispatchService.sendStaffMessage(
                phone, request.getMessage(), customerId, type, channel);
        return ResponseEntity.ok(log);
    }
}
