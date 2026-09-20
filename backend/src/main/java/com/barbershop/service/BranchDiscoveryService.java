package com.barbershop.service;

import com.barbershop.domain.Branch;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.BranchRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.review.ReviewRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class BranchDiscoveryService {

    private final BranchRepository branchRepository;
    private final BarberRepository barberRepository;
    private final ReviewRepository reviewRepository;
    private final ServiceRepository serviceRepository;

    @Data
    @Builder
    public static class BranchDiscoveryItem {
        private UUID id;
        private String name;
        private String area;
        private String locationCity;
        private int chairsCount;
        private BigDecimal latitude;
        private BigDecimal longitude;
        private double distanceKm;
        private int barberCount;
        private String qrBookingUrl;
        private double averageRating;
        private BigDecimal minPriceEtb;
        private boolean listOnMarketplace;
    }

    @Transactional(readOnly = true)
    public List<BranchDiscoveryItem> discoverBranches(
            BigDecimal userLat,
            BigDecimal userLng,
            Double maxDistanceKm,
            String search) {
        String needle = search != null ? search.trim().toLowerCase(Locale.ROOT) : null;

        return branchRepository.findByIsActiveTrue().stream()
                .filter(b -> Boolean.TRUE.equals(b.getListOnMarketplace()))
                .map(branch -> toItem(branch, userLat, userLng))
                .filter(item -> maxDistanceKm == null || maxDistanceKm <= 0 || item.getDistanceKm() <= maxDistanceKm)
                .filter(item -> {
                    if (needle == null || needle.isEmpty()) {
                        return true;
                    }
                    return containsIgnoreCase(item.getName(), needle)
                            || containsIgnoreCase(item.getArea(), needle)
                            || containsIgnoreCase(item.getLocationCity(), needle);
                })
                .sorted(Comparator.comparingDouble(BranchDiscoveryItem::getDistanceKm))
                .toList();
    }

    @Transactional(readOnly = true)
    public BranchDiscoveryItem getBranchQrInfo(UUID branchId) {
        Branch branch = branchRepository.findById(branchId)
                .orElseThrow(() -> new IllegalArgumentException("Branch not found"));
        return toItem(branch, branch.getLatitude(), branch.getLongitude());
    }

    private BranchDiscoveryItem toItem(Branch branch, BigDecimal userLat, BigDecimal userLng) {
        double distance = 0;
        if (userLat != null && userLng != null && branch.getLatitude() != null && branch.getLongitude() != null) {
            distance = haversineKm(
                    userLat.doubleValue(), userLng.doubleValue(),
                    branch.getLatitude().doubleValue(), branch.getLongitude().doubleValue());
        }

        Double avgRating = reviewRepository.averageApprovedRatingByBranchId(branch.getId());
        BigDecimal minPrice = serviceRepository.findMinPriceByBranchId(branch.getId());

        return BranchDiscoveryItem.builder()
                .id(branch.getId())
                .name(branch.getName())
                .area(branch.getArea())
                .locationCity(branch.getLocationCity())
                .chairsCount(branch.getChairsCount())
                .latitude(branch.getLatitude())
                .longitude(branch.getLongitude())
                .distanceKm(Math.round(distance * 10.0) / 10.0)
                .barberCount(barberRepository.findByBranchId(branch.getId()).size())
                .qrBookingUrl("barbershop://book/" + branch.getId())
                .averageRating(Math.round((avgRating != null ? avgRating : 0) * 10.0) / 10.0)
                .minPriceEtb(minPrice != null ? minPrice : BigDecimal.ZERO)
                .listOnMarketplace(Boolean.TRUE.equals(branch.getListOnMarketplace()))
                .build();
    }

    private boolean containsIgnoreCase(String value, String needle) {
        return value != null && value.toLowerCase(Locale.ROOT).contains(needle);
    }

    private double haversineKm(double lat1, double lon1, double lat2, double lon2) {
        double r = 6371;
        double dLat = Math.toRadians(lat2 - lat1);
        double dLon = Math.toRadians(lon2 - lon1);
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
                + Math.cos(Math.toRadians(lat1)) * Math.cos(Math.toRadians(lat2))
                * Math.sin(dLon / 2) * Math.sin(dLon / 2);
        return r * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    }
}
