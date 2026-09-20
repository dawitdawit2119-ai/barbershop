package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Customer;
import com.barbershop.domain.HaircutHistory;
import com.barbershop.domain.StyleCatalogEntry;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.HaircutHistoryRepository;
import com.barbershop.repository.StyleCatalogRepository;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class AiStyleRecommendationService {

    private final StyleCatalogRepository styleCatalogRepository;
    private final CustomerRepository customerRepository;
    private final HaircutHistoryRepository haircutHistoryRepository;
    private final BarberRepository barberRepository;

    @Data
    @Builder
    public static class StyleRecommendation {
        private String styleName;
        private int matchPercentage;
        private String description;
        private String recommendedBarber;
        private UUID recommendedBarberId;
        private String imageUrl;
        private List<String> reasons;
    }

    @Data
    @Builder
    public static class PassportProfile {
        private UUID customerId;
        private String fullName;
        private String faceShape;
        private String hairType;
        private String preferredStyle;
        private String maintenanceLevel;
        private List<HistoryItem> history;
        private List<StyleRecommendation> recommendations;
    }

    @Data
    @Builder
    public static class HistoryItem {
        private UUID id;
        private String serviceName;
        private String guardSides;
        private String neckline;
        private String beardNotes;
        private String barberName;
        private List<String> photoUrls;
        private String createdAt;
    }

    @Data
    public static class PassportUpdateRequest {
        private String faceShape;
        private String hairType;
        private String preferredStyle;
        private String maintenanceLevel;
    }

    @Transactional(readOnly = true)
    public List<StyleRecommendation> getRecommendedStyles(String faceShapePreference) {
        return rankStyles(null, faceShapePreference, null, null, null, null);
    }

    @Transactional(readOnly = true)
    public List<StyleRecommendation> getRecommendedStylesForCustomer(UUID customerId) {
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        List<HaircutHistory> history = haircutHistoryRepository
                .findByCustomerIdOrderByCreatedAtDesc(customerId);
        return rankStyles(
                customerId,
                customer.getFaceShape(),
                customer.getHairType(),
                customer.getPreferredStyle(),
                customer.getMaintenanceLevel(),
                history);
    }

    @Transactional(readOnly = true)
    public PassportProfile getPassport(UUID customerId) {
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        List<HaircutHistory> history = haircutHistoryRepository
                .findByCustomerIdOrderByCreatedAtDesc(customerId);
        return PassportProfile.builder()
                .customerId(customerId)
                .fullName(customer.getFullName())
                .faceShape(customer.getFaceShape())
                .hairType(customer.getHairType())
                .preferredStyle(customer.getPreferredStyle())
                .maintenanceLevel(customer.getMaintenanceLevel())
                .history(history.stream().limit(20).map(h -> HistoryItem.builder()
                        .id(h.getId())
                        .serviceName(h.getServiceName())
                        .guardSides(h.getGuardSides())
                        .neckline(h.getNeckline())
                        .beardNotes(h.getBeardNotes())
                        .barberName(h.getBarber() != null ? h.getBarber().getFullName() : null)
                        .photoUrls(h.getPhotoUrls())
                        .createdAt(h.getCreatedAt() != null ? h.getCreatedAt().toString() : null)
                        .build()).toList())
                .recommendations(rankStyles(
                        customerId,
                        customer.getFaceShape(),
                        customer.getHairType(),
                        customer.getPreferredStyle(),
                        customer.getMaintenanceLevel(),
                        history))
                .build();
    }

    @Transactional
    public PassportProfile updatePassport(UUID customerId, PassportUpdateRequest request) {
        Customer customer = customerRepository.findById(customerId)
                .orElseThrow(() -> new IllegalArgumentException("Customer not found"));
        if (request.getFaceShape() != null) customer.setFaceShape(normalize(request.getFaceShape()));
        if (request.getHairType() != null) customer.setHairType(normalize(request.getHairType()));
        if (request.getPreferredStyle() != null) customer.setPreferredStyle(request.getPreferredStyle().trim());
        if (request.getMaintenanceLevel() != null) customer.setMaintenanceLevel(normalize(request.getMaintenanceLevel()));
        customerRepository.save(customer);
        return getPassport(customerId);
    }

    @Transactional
    public HistoryItem attachPhotos(UUID historyId, List<String> photoUrls) {
        HaircutHistory history = haircutHistoryRepository.findById(historyId)
                .orElseThrow(() -> new IllegalArgumentException("History entry not found"));
        List<String> existing = history.getPhotoUrls() != null ? new ArrayList<>(history.getPhotoUrls()) : new ArrayList<>();
        existing.addAll(photoUrls.stream().filter(u -> u != null && !u.isBlank()).toList());
        history.setPhotoUrls(existing);
        haircutHistoryRepository.save(history);
        return HistoryItem.builder()
                .id(history.getId())
                .serviceName(history.getServiceName())
                .photoUrls(history.getPhotoUrls())
                .build();
    }

    private List<StyleRecommendation> rankStyles(
            UUID customerId,
            String faceShape,
            String hairType,
            String preferredStyle,
            String maintenanceLevel,
            List<HaircutHistory> history) {

        Map<String, Long> pastStyles = history == null ? Map.of() : history.stream()
                .map(HaircutHistory::getServiceName)
                .filter(s -> s != null && !s.isBlank())
                .collect(Collectors.groupingBy(s -> s.toLowerCase(Locale.ROOT), Collectors.counting()));

        String topPast = pastStyles.entrySet().stream()
                .max(Map.Entry.comparingByValue())
                .map(Map.Entry::getKey)
                .orElse(null);

        List<Barber> barbers = barberRepository.findAll().stream()
                .filter(b -> Boolean.TRUE.equals(b.getIsAvailable()))
                .sorted(Comparator.comparing(b -> b.getRating() == null ? 0.0 : -b.getRating().doubleValue()))
                .toList();

        List<StyleRecommendation> results = new ArrayList<>();
        for (StyleCatalogEntry style : styleCatalogRepository.findByIsActiveTrueOrderByStyleNameAsc()) {
            int score = 40;
            List<String> reasons = new ArrayList<>();

            if (faceShape != null && containsToken(style.getFaceShapes(), faceShape)) {
                score += 25;
                reasons.add("Matches " + faceShape + " face shape");
            }
            if (hairType != null && containsToken(style.getHairTypes(), hairType)) {
                score += 15;
                reasons.add("Suits " + hairType + " hair");
            }
            if (maintenanceLevel != null && maintenanceLevel.equalsIgnoreCase(nullToEmpty(style.getMaintenanceLevel()))) {
                score += 10;
                reasons.add("Fits " + maintenanceLevel + " maintenance");
            }
            if (preferredStyle != null && style.getStyleName().toLowerCase(Locale.ROOT).contains(preferredStyle.toLowerCase(Locale.ROOT))) {
                score += 15;
                reasons.add("Matches preferred style");
            }
            if (topPast != null && (style.getStyleName().toLowerCase(Locale.ROOT).contains(topPast)
                    || containsToken(style.getKeywords(), topPast))) {
                score += 12;
                reasons.add("Similar to your past cuts");
            }
            if (preferredStyle == null && faceShape == null && hairType == null) {
                score = Math.min(score + 20, 88);
                reasons.add("Popular catalog style");
            }

            score = Math.min(98, Math.max(45, score));

            Barber barber = pickBarber(barbers, style);
            results.add(StyleRecommendation.builder()
                    .styleName(style.getStyleName())
                    .matchPercentage(score)
                    .description(style.getDescription())
                    .recommendedBarber(barber != null ? barber.getFullName() : "Any available barber")
                    .recommendedBarberId(barber != null ? barber.getId() : null)
                    .imageUrl(style.getImageUrl())
                    .reasons(reasons)
                    .build());
        }

        return results.stream()
                .sorted(Comparator.comparingInt(StyleRecommendation::getMatchPercentage).reversed())
                .limit(5)
                .toList();
    }

    private Barber pickBarber(List<Barber> barbers, StyleCatalogEntry style) {
        if (barbers.isEmpty()) return null;
        String keywords = nullToEmpty(style.getKeywords()).toLowerCase(Locale.ROOT);
        return barbers.stream()
                .filter(b -> b.getFullName() != null)
                .filter(b -> keywords.isBlank() || b.getFullName().toLowerCase(Locale.ROOT).contains("dawit")
                        || keywords.contains("fade"))
                .findFirst()
                .orElse(barbers.get(0));
    }

    private boolean containsToken(String csv, String token) {
        if (csv == null || token == null) return false;
        String needle = token.toLowerCase(Locale.ROOT).trim();
        for (String part : csv.split(",")) {
            if (part.trim().equalsIgnoreCase(needle) || part.trim().toLowerCase(Locale.ROOT).contains(needle)) {
                return true;
            }
        }
        return false;
    }

    private String normalize(String value) {
        return value == null ? null : value.trim().toLowerCase(Locale.ROOT);
    }

    private String nullToEmpty(String value) {
        return value == null ? "" : value;
    }
}
