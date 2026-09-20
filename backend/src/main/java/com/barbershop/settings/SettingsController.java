package com.barbershop.settings;

import com.barbershop.erp.ErpPermissionService;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.security.AuthenticatedUser;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/admin/settings")
@RequiredArgsConstructor
public class SettingsController {

    private final SettingsService settingsService;
    private final ErpPermissionService erpPermissionService;

    @GetMapping
    public ResponseEntity<SettingsService.SettingsSnapshot> getSettings() {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "settings.manage");
        return ResponseEntity.ok(settingsService.getSettings(user));
    }

    @PutMapping
    public ResponseEntity<SettingsService.SettingsSnapshot> updateSettings(@RequestBody UpdateSettingsRequest request) {
        AuthenticatedUser user = SecurityUtils.requireAuthenticated();
        erpPermissionService.requirePermission(user, "settings.manage");
        return ResponseEntity.ok(settingsService.updateSettings(user, request.getValues()));
    }

    @Data
    public static class UpdateSettingsRequest {
        private Map<String, String> values;
    }
}
