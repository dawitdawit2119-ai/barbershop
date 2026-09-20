package com.barbershop.service;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.PosOrder;
import com.barbershop.repository.BarberRepository;
import com.barbershop.repository.PosOrderRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class StaffEconomicsServiceTest {

    @Mock
    private BarberRepository barberRepository;

    @Mock
    private PosOrderRepository posOrderRepository;

    @InjectMocks
    private StaffEconomicsService staffEconomicsService;

    private UUID barberId;
    private Branch branch;

    @BeforeEach
    void setUp() {
        barberId = UUID.randomUUID();
        branch = Branch.builder().id(UUID.randomUUID()).name("Bole Branch").build();
    }

    @Test
    void testCommissionCalculation() {
        Barber barber = Barber.builder()
                .id(barberId)
                .fullName("Dawit Abera")
                .branch(branch)
                .compensationType("COMMISSION")
                .commissionRate(BigDecimal.valueOf(40.00))
                .build();

        PosOrder order = PosOrder.builder()
                .barber(barber)
                .totalEtb(BigDecimal.valueOf(1000.00))
                .build();

        when(barberRepository.findById(barberId)).thenReturn(Optional.of(barber));
        when(posOrderRepository.findByBranchIdAndCreatedAtBetween(any(), any(), any()))
                .thenReturn(List.of(order));

        ZonedDateTime now = ZonedDateTime.now();
        var report = staffEconomicsService.calculatePayout(barberId, now.minusDays(1), now.plusDays(1));

        assertEquals(0, BigDecimal.valueOf(400.00).compareTo(report.getCalculatedPayout()));
        assertEquals(0, BigDecimal.valueOf(600.00).compareTo(report.getShopNetShare()));
    }
}
