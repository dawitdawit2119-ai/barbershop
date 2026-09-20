package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import com.barbershop.domain.PricingRule;
import com.barbershop.domain.ServiceEntity;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.PricingRuleRepository;
import com.barbershop.repository.ServiceRepository;
import com.barbershop.settings.SettingsService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class DynamicPricingServiceTest {

    @Mock private ServiceRepository serviceRepository;
    @Mock private BarberRepository barberRepository;
    @Mock private PricingRuleRepository pricingRuleRepository;
    @Mock private SettingsService settingsService;

    @InjectMocks
    private DynamicPricingService dynamicPricingService;

    @Test
    void appliesWeekendAndVipRulesFromDatabase() {
        UUID orgId = UUID.randomUUID();
        UUID serviceId = UUID.randomUUID();
        UUID barberId = UUID.randomUUID();
        Organization org = Organization.builder().id(orgId).name("Kemekem").build();
        Branch branch = Branch.builder().id(UUID.randomUUID()).organization(org).name("Bole").build();
        ServiceEntity service = ServiceEntity.builder()
                .id(serviceId)
                .branch(branch)
                .name("Fade")
                .priceEtb(BigDecimal.valueOf(400))
                .build();
        Barber barber = Barber.builder()
                .id(barberId)
                .branch(branch)
                .fullName("Dawit")
                .rating(BigDecimal.valueOf(4.95))
                .build();

        when(serviceRepository.findById(serviceId)).thenReturn(Optional.of(service));
        when(barberRepository.findById(barberId)).thenReturn(Optional.of(barber));
        when(pricingRuleRepository.findByOrganizationIdAndIsActiveTrueOrderByPriorityDesc(orgId)).thenReturn(List.of(
                PricingRule.builder().name("Weekend").ruleType("WEEKEND_PEAK").amountEtb(BigDecimal.valueOf(50))
                        .amountType("FIXED").appliesWeekend(true).priority(10).isActive(true).build(),
                PricingRule.builder().name("VIP").ruleType("VIP_BARBER").amountEtb(BigDecimal.valueOf(100))
                        .amountType("FIXED").minBarberRating(BigDecimal.valueOf(4.9)).priority(20).isActive(true).build()
        ));

        ZonedDateTime saturday = ZonedDateTime.of(2026, 9, 12, 15, 0, 0, 0, ZoneId.of("Africa/Addis_Ababa"));
        var quote = dynamicPricingService.calculatePrice(serviceId, barberId, saturday);

        assertEquals(0, quote.getFinalPriceEtb().compareTo(BigDecimal.valueOf(550)));
        assertTrue(quote.getAppliedRules().contains("Weekend"));
        assertTrue(quote.getAppliedRules().contains("VIP"));
    }
}
