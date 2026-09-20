package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.ServiceRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class BookingCatalogService {

    private final BranchRepository branchRepository;
    private final ServiceRepository serviceRepository;
    private final BarberRepository barberRepository;

    @Data
    @Builder
    public static class BranchOption {
        private UUID id;
        private String name;
        private String area;
        private String locationCity;
        private int chairsCount;
    }

    @Data
    @Builder
    public static class ServiceOption {
        private UUID id;
        private String name;
        private String description;
        private int durationMinutes;
        private BigDecimal priceEtb;
    }

    @Data
    @Builder
    public static class BarberOption {
        private UUID id;
        private String fullName;
        private BigDecimal rating;
        private int totalReviews;
        private boolean available;
    }

    @Data
    @Builder
    public static class BranchCatalog {
        private UUID branchId;
        private String branchName;
        private String area;
        private List<ServiceOption> services;
        private List<BarberOption> barbers;
    }

    @Transactional(readOnly = true)
    public List<BranchOption> listActiveBranches() {
        return branchRepository.findByIsActiveTrue().stream()
                .map(this::toBranchOption)
                .toList();
    }

    @Transactional(readOnly = true)
    public BranchCatalog getBranchCatalog(UUID branchId) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));

        List<ServiceOption> services = serviceRepository.findByBranchId(branchId).stream()
                .map(this::toServiceOption)
                .toList();

        List<BarberOption> barbers = barberRepository.findByBranchId(branchId).stream()
                .map(this::toBarberOption)
                .toList();

        return BranchCatalog.builder()
                .branchId(branch.getId())
                .branchName(branch.getName())
                .area(branch.getArea())
                .services(services)
                .barbers(barbers)
                .build();
    }

    private BranchOption toBranchOption(Branch branch) {
        return BranchOption.builder()
                .id(branch.getId())
                .name(branch.getName())
                .area(branch.getArea())
                .locationCity(branch.getLocationCity())
                .chairsCount(branch.getChairsCount())
                .build();
    }

    private ServiceOption toServiceOption(ServiceEntity service) {
        return ServiceOption.builder()
                .id(service.getId())
                .name(service.getName())
                .description(service.getDescription())
                .durationMinutes(service.getDurationMinutes())
                .priceEtb(service.getPriceEtb())
                .build();
    }

    private BarberOption toBarberOption(Barber barber) {
        return BarberOption.builder()
                .id(barber.getId())
                .fullName(barber.getFullName())
                .rating(barber.getRating())
                .totalReviews(barber.getTotalReviews() != null ? barber.getTotalReviews() : 0)
                .available(Boolean.TRUE.equals(barber.getIsAvailable()))
                .build();
    }
}
