package com.barbershop.service;

import com.barbershop.domain.Customer;
import com.barbershop.domain.StyleCatalogEntry;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.CustomerRepository;
import com.barbershop.repository.HaircutHistoryRepository;
import com.barbershop.repository.StyleCatalogRepository;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class AiStyleRecommendationServiceTest {

    @Mock private StyleCatalogRepository styleCatalogRepository;
    @Mock private CustomerRepository customerRepository;
    @Mock private HaircutHistoryRepository haircutHistoryRepository;
    @Mock private BarberRepository barberRepository;

    @InjectMocks
    private AiStyleRecommendationService service;

    @Test
    void ranksStylesUsingPassportAndCatalog() {
        UUID customerId = UUID.randomUUID();
        Customer customer = Customer.builder()
                .id(customerId)
                .fullName("Abebe")
                .phone("+251911000000")
                .faceShape("oval")
                .hairType("wavy")
                .preferredStyle("fade")
                .maintenanceLevel("medium")
                .build();

        when(customerRepository.findById(customerId)).thenReturn(Optional.of(customer));
        when(haircutHistoryRepository.findByCustomerIdOrderByCreatedAtDesc(customerId)).thenReturn(List.of());
        when(barberRepository.findAll()).thenReturn(List.of());
        when(styleCatalogRepository.findByIsActiveTrueOrderByStyleNameAsc()).thenReturn(List.of(
                StyleCatalogEntry.builder()
                        .styleName("Low Fade + Textured Crop")
                        .description("Sharp sides")
                        .faceShapes("oval,square")
                        .hairTypes("straight,wavy")
                        .maintenanceLevel("MEDIUM")
                        .keywords("fade,crop")
                        .isActive(true)
                        .build(),
                StyleCatalogEntry.builder()
                        .styleName("Buzz Cut + Soft Taper")
                        .description("Low maintenance")
                        .faceShapes("round")
                        .hairTypes("coily")
                        .maintenanceLevel("LOW")
                        .keywords("buzz")
                        .isActive(true)
                        .build()
        ));

        List<AiStyleRecommendationService.StyleRecommendation> results =
                service.getRecommendedStylesForCustomer(customerId);

        assertFalse(results.isEmpty());
        assertEquals("Low Fade + Textured Crop", results.get(0).getStyleName());
        assertTrue(results.get(0).getMatchPercentage() > results.get(results.size() - 1).getMatchPercentage()
                || results.size() == 1);
        assertTrue(results.get(0).getReasons().stream().anyMatch(r -> r.toLowerCase().contains("oval")));
    }
}
