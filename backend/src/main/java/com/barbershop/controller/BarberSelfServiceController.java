package com.barbershop.controller;

import com.barbershop.booking.BarberScheduleBreak;
import com.barbershop.booking.BarberScheduleBreakRepository;
import com.barbershop.booking.BarberTimeOff;
import com.barbershop.booking.BarberTimeOffRepository;
import com.barbershop.booking.BookingAvailabilityController;
import com.barbershop.domain.Barber;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BarberRepository;
import com.barbershop.service.AdminManagementService;
import com.barbershop.service.MinioMediaService;
import jakarta.validation.Valid;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/barbers/me")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class BarberSelfServiceController {

    private final TenantAccessService tenantAccessService;
    private final AdminManagementService adminManagementService;
    private final BarberScheduleBreakRepository breakRepository;
    private final BarberTimeOffRepository timeOffRepository;
    private final BarberRepository barberRepository;
    private final MinioMediaService minioMediaService;
    private final com.barbershop.service.QueueService queueService;

    @GetMapping("/schedules")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<List<AdminManagementService.ScheduleDto>> getSchedules() {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        return ResponseEntity.ok(adminManagementService.getBarberSchedule(barberId));
    }

    @PutMapping("/schedules")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<List<AdminManagementService.ScheduleDto>> replaceSchedules(
            @RequestBody List<AdminManagementService.ScheduleEntryRequest> entries) {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        return ResponseEntity.ok(adminManagementService.replaceBarberSchedule(barberId, entries));
    }

    @GetMapping("/availability")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<AvailabilityResponse> getAvailability() {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        return ResponseEntity.ok(new AvailabilityResponse(Boolean.TRUE.equals(barber.getIsAvailable())));
    }

    @PatchMapping("/availability")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<AvailabilityResponse> setAvailability(@RequestBody AvailabilityRequest request) {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        barber.setIsAvailable(request.isAvailable());
        barberRepository.save(barber);
        queueService.onBarberAvailabilityChanged(barberId, request.isAvailable());
        return ResponseEntity.ok(new AvailabilityResponse(barber.getIsAvailable()));
    }

    @GetMapping("/breaks")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<List<BarberScheduleBreak>> listBreaks() {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        return ResponseEntity.ok(breakRepository.findByBarber_IdOrderByDayOfWeekAscStartTimeAsc(barberId));
    }

    @PostMapping("/breaks")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<BarberScheduleBreak> addBreak(@Valid @RequestBody BookingAvailabilityController.BreakRequest request) {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        BarberScheduleBreak breakEntry = breakRepository.save(BarberScheduleBreak.builder()
                .barber(barber)
                .dayOfWeek(request.getDayOfWeek())
                .startTime(request.getStartTime())
                .endTime(request.getEndTime())
                .label(request.getLabel())
                .build());
        return ResponseEntity.ok(breakEntry);
    }

    @DeleteMapping("/breaks/{breakId}")
    @PreAuthorize("hasAuthority('BARBER')")
    @Transactional
    public ResponseEntity<Void> deleteBreak(@PathVariable UUID breakId) {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        BarberScheduleBreak breakEntry = breakRepository.findById(breakId)
                .orElseThrow(() -> new IllegalArgumentException("Break not found"));
        if (!breakEntry.getBarber().getId().equals(barberId)) {
            throw new org.springframework.security.access.AccessDeniedException("Cannot delete another barber's break");
        }
        breakRepository.delete(breakEntry);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/time-off")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<List<BarberTimeOff>> listTimeOff() {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        return ResponseEntity.ok(timeOffRepository.findByBarber_IdOrderByStartDateDesc(barberId));
    }

    @PostMapping("/time-off")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<BarberTimeOff> addTimeOff(@Valid @RequestBody BookingAvailabilityController.TimeOffRequest request) {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        Barber barber = barberRepository.findById(barberId)
                .orElseThrow(() -> new IllegalArgumentException("Barber not found"));
        BarberTimeOff timeOff = timeOffRepository.save(BarberTimeOff.builder()
                .barber(barber)
                .startDate(request.getStartDate())
                .endDate(request.getEndDate())
                .reason(request.getReason())
                .build());
        return ResponseEntity.ok(timeOff);
    }

    @DeleteMapping("/time-off/{timeOffId}")
    @PreAuthorize("hasAuthority('BARBER')")
    @Transactional
    public ResponseEntity<Void> deleteTimeOff(@PathVariable UUID timeOffId) {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        BarberTimeOff timeOff = timeOffRepository.findById(timeOffId)
                .orElseThrow(() -> new IllegalArgumentException("Time off not found"));
        if (!timeOff.getBarber().getId().equals(barberId)) {
            throw new org.springframework.security.access.AccessDeniedException("Cannot delete another barber's time off");
        }
        timeOffRepository.delete(timeOff);
        return ResponseEntity.noContent().build();
    }


    @GetMapping("/portfolio")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<List<Map<String, String>>> listPortfolio() throws Exception {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        return ResponseEntity.ok(minioMediaService.listPortfolioPhotos(barberId));
    }

    @PostMapping(value = "/portfolio", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<Map<String, String>> uploadPortfolio(@RequestParam("file") MultipartFile file) throws Exception {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        MinioMediaService.UploadResult result = minioMediaService.uploadPortfolioPhoto(barberId, file);
        return ResponseEntity.ok(Map.of(
                "objectKey", result.getObjectKey(),
                "url", result.getOriginalUrl(),
                "thumbnailUrl", result.getThumbnailUrl()
        ));
    }

    @DeleteMapping("/portfolio")
    @PreAuthorize("hasAuthority('BARBER')")
    public ResponseEntity<Void> deletePortfolio(@RequestParam("objectKey") String objectKey) throws Exception {
        UUID barberId = tenantAccessService.requireOwnBarberId(SecurityUtils.requireAuthenticated());
        minioMediaService.deletePortfolioPhoto(barberId, objectKey);
        return ResponseEntity.noContent().build();
    }

    @Data
    public static class AvailabilityRequest {
        private boolean available;
    }

    @Data
    public static class AvailabilityResponse {
        private final boolean available;
    }
}
