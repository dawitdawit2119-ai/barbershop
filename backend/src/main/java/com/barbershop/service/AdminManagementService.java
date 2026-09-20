package com.barbershop.service;

import com.barbershop.audit.Auditable;
import com.barbershop.audit.AuditService;
import com.barbershop.domain.Barber;
import com.barbershop.domain.BarberSchedule;
import com.barbershop.domain.Branch;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.organization.SecurityUtils;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BarberScheduleRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.ServiceRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Lazy;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

@Service
public class AdminManagementService {

    private final BranchRepository branchRepository;
    private final ServiceRepository serviceRepository;
    private final BarberRepository barberRepository;
    private final BarberScheduleRepository barberScheduleRepository;
    private final TenantAccessService tenantAccessService;
    private final AuditService auditService;
    private final SaasSubscriptionService saasSubscriptionService;
    private final QueueService queueService;

    public AdminManagementService(
            BranchRepository branchRepository,
            ServiceRepository serviceRepository,
            BarberRepository barberRepository,
            BarberScheduleRepository barberScheduleRepository,
            TenantAccessService tenantAccessService,
            AuditService auditService,
            SaasSubscriptionService saasSubscriptionService,
            @Lazy QueueService queueService) {
        this.branchRepository = branchRepository;
        this.serviceRepository = serviceRepository;
        this.barberRepository = barberRepository;
        this.barberScheduleRepository = barberScheduleRepository;
        this.tenantAccessService = tenantAccessService;
        this.auditService = auditService;
        this.saasSubscriptionService = saasSubscriptionService;
        this.queueService = queueService;
    }

    @Data
    @Builder
    public static class ServiceDto {
        private UUID id;
        private UUID branchId;
        private String name;
        private String description;
        private int durationMinutes;
        private BigDecimal priceEtb;
    }

    @Data
    @Builder
    public static class BarberDto {
        private UUID id;
        private UUID branchId;
        private String fullName;
        private String phone;
        private BigDecimal rating;
        private String compensationType;
        private BigDecimal commissionRate;
        private BigDecimal monthlySalary;
        private BigDecimal chairRentWeekly;
        private boolean available;
    }

    @Data
    @Builder
    public static class ScheduleDto {
        private UUID id;
        private int dayOfWeek;
        private String dayLabel;
        private LocalTime startTime;
        private LocalTime endTime;
        private boolean active;
    }

    @Data
    public static class UpsertServiceRequest {
        private String name;
        private String description;
        private Integer durationMinutes;
        private BigDecimal priceEtb;
    }

    @Data
    public static class UpsertBarberRequest {
        private String fullName;
        private String phone;
        private String compensationType;
        private BigDecimal commissionRate;
        private BigDecimal monthlySalary;
        private BigDecimal chairRentWeekly;
        private Boolean isAvailable;
    }

    @Data
    public static class ScheduleEntryRequest {
        private int dayOfWeek;
        private LocalTime startTime;
        private LocalTime endTime;
        private Boolean active;
    }

    public List<ServiceDto> listServices(UUID branchId) {
        tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);
        return serviceRepository.findByBranchId(branchId).stream().map(this::toServiceDto).toList();
    }

    @Transactional
    @Auditable(action = "SERVICE_CREATED", entityName = "Service")
    public ServiceDto createService(UUID branchId, UpsertServiceRequest request) {
        Branch branch = tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);

        ServiceEntity service = ServiceEntity.builder()
                .branch(branch)
                .name(request.getName())
                .description(request.getDescription())
                .durationMinutes(request.getDurationMinutes())
                .priceEtb(request.getPriceEtb())
                .build();

        return toServiceDto(serviceRepository.save(service));
    }

    @Transactional
    @Auditable(action = "SERVICE_UPDATED", entityName = "Service")
    public ServiceDto updateService(UUID serviceId, UpsertServiceRequest request) {
        ServiceEntity service = tenantAccessService.requireServiceAccess(
                SecurityUtils.requireAuthenticated(), serviceId);

        String oldPrice = service.getPriceEtb() != null ? service.getPriceEtb().toPlainString() : null;
        service.setName(request.getName());
        service.setDescription(request.getDescription());
        service.setDurationMinutes(request.getDurationMinutes());
        service.setPriceEtb(request.getPriceEtb());

        ServiceEntity saved = serviceRepository.save(service);
        if (request.getPriceEtb() != null && oldPrice != null
                && !oldPrice.equals(request.getPriceEtb().toPlainString())) {
            auditService.record("PRICE_CHANGE", "Service", serviceId,
                    oldPrice + " ETB", request.getPriceEtb().toPlainString() + " ETB");
        }
        return toServiceDto(saved);
    }

    @Transactional
    @Auditable(action = "SERVICE_DELETED", entityName = "Service")
    public void deleteService(UUID serviceId) {
        tenantAccessService.requireServiceAccess(SecurityUtils.requireAuthenticated(), serviceId);
        serviceRepository.deleteById(serviceId);
    }

    public List<BarberDto> listBarbers(UUID branchId) {
        tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);
        return barberRepository.findByBranchId(branchId).stream().map(this::toBarberDto).toList();
    }

    @Transactional
    @Auditable(action = "BARBER_CREATED", entityName = "Barber")
    public BarberDto createBarber(UUID branchId, UpsertBarberRequest request) {
        Branch branch = tenantAccessService.requireBranchAccess(SecurityUtils.requireAuthenticated(), branchId);
        saasSubscriptionService.assertCanCreateBarber(branch.getOrganization().getId());

        Barber barber = Barber.builder()
                .branch(branch)
                .fullName(request.getFullName())
                .phone(request.getPhone())
                .rating(BigDecimal.valueOf(5.0))
                .totalReviews(0)
                .compensationType(request.getCompensationType() != null ? request.getCompensationType() : "COMMISSION")
                .commissionRate(request.getCommissionRate() != null ? request.getCommissionRate() : BigDecimal.valueOf(40))
                .monthlySalary(request.getMonthlySalary() != null ? request.getMonthlySalary() : BigDecimal.ZERO)
                .chairRentWeekly(request.getChairRentWeekly() != null ? request.getChairRentWeekly() : BigDecimal.ZERO)
                .isAvailable(request.getIsAvailable() == null || request.getIsAvailable())
                .build();

        Barber saved = barberRepository.save(barber);
        seedDefaultSchedule(saved);
        return toBarberDto(saved);
    }

    @Transactional
    @Auditable(action = "BARBER_UPDATED", entityName = "Barber")
    public BarberDto updateBarber(UUID barberId, UpsertBarberRequest request) {
        Barber barber = tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);

        barber.setFullName(request.getFullName());
        barber.setPhone(request.getPhone());
        if (request.getCompensationType() != null) {
            barber.setCompensationType(request.getCompensationType());
        }
        if (request.getCommissionRate() != null) {
            barber.setCommissionRate(request.getCommissionRate());
        }
        if (request.getMonthlySalary() != null) {
            barber.setMonthlySalary(request.getMonthlySalary());
        }
        if (request.getChairRentWeekly() != null) {
            barber.setChairRentWeekly(request.getChairRentWeekly());
        }
        if (request.getIsAvailable() != null) {
            barber.setIsAvailable(request.getIsAvailable());
        }

        Barber saved = barberRepository.save(barber);
        if (request.getIsAvailable() != null) {
            queueService.onBarberAvailabilityChanged(saved.getId(), request.getIsAvailable());
        }
        return toBarberDto(saved);
    }

    public List<ScheduleDto> getBarberSchedule(UUID barberId) {
        tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);
        return barberScheduleRepository.findByBarberIdOrderByDayOfWeekAsc(barberId).stream()
                .map(this::toScheduleDto)
                .toList();
    }

    @Transactional
    @Auditable(action = "SCHEDULE_UPDATED", entityName = "BarberSchedule")
    public List<ScheduleDto> replaceBarberSchedule(UUID barberId, List<ScheduleEntryRequest> entries) {
        Barber barber = tenantAccessService.requireBarberAccess(SecurityUtils.requireAuthenticated(), barberId);

        barberScheduleRepository.deleteByBarberId(barberId);

        List<BarberSchedule> saved = entries.stream()
                .map(entry -> BarberSchedule.builder()
                        .barber(barber)
                        .dayOfWeek(entry.getDayOfWeek())
                        .startTime(entry.getStartTime())
                        .endTime(entry.getEndTime())
                        .isActive(entry.getActive() == null || entry.getActive())
                        .build())
                .map(barberScheduleRepository::save)
                .toList();

        return saved.stream().map(this::toScheduleDto).toList();
    }

    private void seedDefaultSchedule(Barber barber) {
        for (int day = 1; day <= 7; day++) {
            barberScheduleRepository.save(BarberSchedule.builder()
                    .barber(barber)
                    .dayOfWeek(day)
                    .startTime(LocalTime.of(8, 0))
                    .endTime(LocalTime.of(20, 0))
                    .isActive(day <= 6)
                    .build());
        }
    }

    private ServiceDto toServiceDto(ServiceEntity service) {
        return ServiceDto.builder()
                .id(service.getId())
                .branchId(service.getBranch().getId())
                .name(service.getName())
                .description(service.getDescription())
                .durationMinutes(service.getDurationMinutes())
                .priceEtb(service.getPriceEtb())
                .build();
    }

    private BarberDto toBarberDto(Barber barber) {
        return BarberDto.builder()
                .id(barber.getId())
                .branchId(barber.getBranch().getId())
                .fullName(barber.getFullName())
                .phone(barber.getPhone())
                .rating(barber.getRating())
                .compensationType(barber.getCompensationType())
                .commissionRate(barber.getCommissionRate())
                .monthlySalary(barber.getMonthlySalary())
                .chairRentWeekly(barber.getChairRentWeekly())
                .available(Boolean.TRUE.equals(barber.getIsAvailable()))
                .build();
    }

    private ScheduleDto toScheduleDto(BarberSchedule schedule) {
        return ScheduleDto.builder()
                .id(schedule.getId())
                .dayOfWeek(schedule.getDayOfWeek())
                .dayLabel(dayLabel(schedule.getDayOfWeek()))
                .startTime(schedule.getStartTime())
                .endTime(schedule.getEndTime())
                .active(Boolean.TRUE.equals(schedule.getIsActive()))
                .build();
    }

    private String dayLabel(int dayOfWeek) {
        return switch (dayOfWeek) {
            case 1 -> "Monday";
            case 2 -> "Tuesday";
            case 3 -> "Wednesday";
            case 4 -> "Thursday";
            case 5 -> "Friday";
            case 6 -> "Saturday";
            case 7 -> "Sunday";
            default -> "Day " + dayOfWeek;
        };
    }
}
