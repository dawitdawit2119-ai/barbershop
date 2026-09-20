package com.barbershop.controller;

import com.barbershop.service.AdminManagementService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/admin")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class AdminManagementController {

    private final AdminManagementService adminManagementService;

    @GetMapping("/branches/{branchId}/services")
    public ResponseEntity<List<AdminManagementService.ServiceDto>> listServices(@PathVariable UUID branchId) {
        return ResponseEntity.ok(adminManagementService.listServices(branchId));
    }

    @PostMapping("/branches/{branchId}/services")
    public ResponseEntity<AdminManagementService.ServiceDto> createService(
            @PathVariable UUID branchId,
            @RequestBody AdminManagementService.UpsertServiceRequest request) {
        return ResponseEntity.ok(adminManagementService.createService(branchId, request));
    }

    @PutMapping("/services/{serviceId}")
    public ResponseEntity<AdminManagementService.ServiceDto> updateService(
            @PathVariable UUID serviceId,
            @RequestBody AdminManagementService.UpsertServiceRequest request) {
        return ResponseEntity.ok(adminManagementService.updateService(serviceId, request));
    }

    @DeleteMapping("/services/{serviceId}")
    public ResponseEntity<Void> deleteService(@PathVariable UUID serviceId) {
        adminManagementService.deleteService(serviceId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/branches/{branchId}/barbers")
    public ResponseEntity<List<AdminManagementService.BarberDto>> listBarbers(@PathVariable UUID branchId) {
        return ResponseEntity.ok(adminManagementService.listBarbers(branchId));
    }

    @PostMapping("/branches/{branchId}/barbers")
    public ResponseEntity<AdminManagementService.BarberDto> createBarber(
            @PathVariable UUID branchId,
            @RequestBody AdminManagementService.UpsertBarberRequest request) {
        return ResponseEntity.ok(adminManagementService.createBarber(branchId, request));
    }

    @PutMapping("/barbers/{barberId}")
    public ResponseEntity<AdminManagementService.BarberDto> updateBarber(
            @PathVariable UUID barberId,
            @RequestBody AdminManagementService.UpsertBarberRequest request) {
        return ResponseEntity.ok(adminManagementService.updateBarber(barberId, request));
    }

    @GetMapping("/barbers/{barberId}/schedules")
    public ResponseEntity<List<AdminManagementService.ScheduleDto>> getSchedules(@PathVariable UUID barberId) {
        return ResponseEntity.ok(adminManagementService.getBarberSchedule(barberId));
    }

    @PutMapping("/barbers/{barberId}/schedules")
    public ResponseEntity<List<AdminManagementService.ScheduleDto>> replaceSchedules(
            @PathVariable UUID barberId,
            @RequestBody List<AdminManagementService.ScheduleEntryRequest> entries) {
        return ResponseEntity.ok(adminManagementService.replaceBarberSchedule(barberId, entries));
    }
}
