package com.barbershop.controller;

import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.service.MinioMediaService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/media")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class MediaController {

    private final MinioMediaService minioMediaService;
    private final TenantAccessService tenantAccessService;

    @PostMapping("/upload/haircut")
    @PreAuthorize("isAuthenticated()")
    public ResponseEntity<Map<String, String>> uploadHaircutPhoto(
            @RequestParam("customerId") UUID customerId,
            @RequestParam("file") MultipartFile file) {
        tenantAccessService.requireCustomerDataAccess(SecurityUtils.requireAuthenticated(), customerId);
        try {
            MinioMediaService.UploadResult result = minioMediaService.uploadHaircutPhoto(customerId, file);
            return ResponseEntity.ok(Map.of(
                    "photoUrl", result.getOriginalUrl(),
                    "mediumUrl", result.getMediumUrl(),
                    "thumbnailUrl", result.getThumbnailUrl(),
                    "objectKey", result.getObjectKey()
            ));
        } catch (IllegalArgumentException ex) {
            return ResponseEntity.badRequest().body(Map.of("error", ex.getMessage()));
        } catch (Exception e) {
            return ResponseEntity.internalServerError().body(Map.of("error", e.getMessage()));
        }
    }
}
