package com.barbershop.payroll;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import com.barbershop.repository.BarberRepository;
import com.barbershop.service.StaffEconomicsService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class PayrollServiceTest {

    @Mock private PayrollRunRepository payrollRunRepository;
    @Mock private BarberRepository barberRepository;
    @Mock private StaffEconomicsService staffEconomicsService;

    @InjectMocks
    private PayrollService payrollService;

    private UUID branchId;
    private UUID runId;
    private UUID barberId;
    private Branch branch;
    private Barber barber;

    @BeforeEach
    void setUp() {
        branchId = UUID.randomUUID();
        runId = UUID.randomUUID();
        barberId = UUID.randomUUID();
        Organization org = Organization.builder().id(UUID.randomUUID()).build();
        branch = Branch.builder().id(branchId).organization(org).name("Bole").build();
        barber = Barber.builder().id(barberId).fullName("Abebe").branch(branch)
                .compensationType("COMMISSION").build();
    }

    @Test
    void markPaid_locksRun() {
        PayrollRun run = PayrollRun.builder()
                .id(runId)
                .branch(branch)
                .organization(branch.getOrganization())
                .periodStart(LocalDate.of(2026, 9, 1))
                .periodEnd(LocalDate.of(2026, 9, 30))
                .status("APPROVED")
                .totalEtb(new BigDecimal("1000"))
                .lines(new ArrayList<>())
                .build();

        when(payrollRunRepository.findById(runId)).thenReturn(Optional.of(run));
        when(payrollRunRepository.save(any(PayrollRun.class))).thenAnswer(inv -> inv.getArgument(0));

        var dto = payrollService.markPaid(runId);

        assertEquals("PAID", dto.getStatus());
        assertTrue(dto.isLocked());
        assertTrue(run.isLocked());
        assertTrue(run.getLockedAt() != null);
        assertTrue(run.getPaidAt() != null);
    }

    @Test
    void recalculate_rejectsPaidRun() {
        PayrollRun run = PayrollRun.builder()
                .id(runId)
                .branch(branch)
                .status("PAID")
                .lockedAt(ZonedDateTime.now())
                .periodStart(LocalDate.of(2026, 9, 1))
                .periodEnd(LocalDate.of(2026, 9, 30))
                .totalEtb(BigDecimal.TEN)
                .lines(new ArrayList<>())
                .build();

        when(payrollRunRepository.findById(runId)).thenReturn(Optional.of(run));

        assertThrows(IllegalStateException.class, () -> payrollService.recalculate(runId));
        verify(staffEconomicsService, never()).calculatePayout(any(), any(), any());
    }

    @Test
    void recalculate_rejectsApprovedRun() {
        PayrollRun run = PayrollRun.builder()
                .id(runId)
                .branch(branch)
                .status("APPROVED")
                .periodStart(LocalDate.of(2026, 9, 1))
                .periodEnd(LocalDate.of(2026, 9, 30))
                .totalEtb(BigDecimal.TEN)
                .lines(new ArrayList<>())
                .build();

        when(payrollRunRepository.findById(runId)).thenReturn(Optional.of(run));

        IllegalStateException ex = assertThrows(IllegalStateException.class,
                () -> payrollService.recalculate(runId));
        assertTrue(ex.getMessage().contains("DRAFT"));
    }

    @Test
    void createRun_rejectsOverlapWithPaidPeriod() {
        when(payrollRunRepository.findLockedOverlapping(
                eq(branchId), any(LocalDate.class), any(LocalDate.class)))
                .thenReturn(List.of(PayrollRun.builder()
                        .id(runId)
                        .status("PAID")
                        .periodStart(LocalDate.of(2026, 9, 1))
                        .periodEnd(LocalDate.of(2026, 9, 30))
                        .build()));

        IllegalStateException ex = assertThrows(IllegalStateException.class,
                () -> payrollService.createRun(
                        branch, LocalDate.of(2026, 9, 15), LocalDate.of(2026, 9, 20)));
        assertTrue(ex.getMessage().toLowerCase().contains("locked")
                || ex.getMessage().toLowerCase().contains("overlap"));
        verify(barberRepository, never()).findByBranchId(any());
    }

    @Test
    void adjustLine_updatesAmountOnDraft() {
        PayrollRunLine line = PayrollRunLine.builder()
                .id(UUID.randomUUID())
                .barber(barber)
                .compensationType("COMMISSION")
                .revenueEtb(new BigDecimal("1000"))
                .commissionEtb(new BigDecimal("400"))
                .salaryEtb(BigDecimal.ZERO)
                .chairRentEtb(BigDecimal.ZERO)
                .adjustmentEtb(BigDecimal.ZERO)
                .amountEtb(new BigDecimal("400"))
                .build();
        PayrollRun run = PayrollRun.builder()
                .id(runId)
                .branch(branch)
                .organization(branch.getOrganization())
                .status("DRAFT")
                .periodStart(LocalDate.of(2026, 9, 1))
                .periodEnd(LocalDate.of(2026, 9, 30))
                .totalEtb(new BigDecimal("400"))
                .lines(new ArrayList<>(List.of(line)))
                .build();
        line.setRun(run);

        when(payrollRunRepository.findById(runId)).thenReturn(Optional.of(run));
        when(payrollRunRepository.save(any(PayrollRun.class))).thenAnswer(inv -> inv.getArgument(0));

        var dto = payrollService.adjustLine(runId, line.getId(), new BigDecimal("50"), "Bonus");

        assertEquals(0, new BigDecimal("450.00").compareTo(dto.getTotalEtb()));
        assertEquals(0, new BigDecimal("50.00").compareTo(dto.getLines().get(0).getAdjustmentEtb()));
        assertEquals("Bonus", dto.getLines().get(0).getNotes());
    }
}
