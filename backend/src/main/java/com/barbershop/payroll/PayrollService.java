package com.barbershop.payroll;

import com.barbershop.domain.Barber;
import com.barbershop.domain.Branch;
import com.barbershop.repository.BarberRepository;
import com.barbershop.service.StaffEconomicsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PayrollService {

    private final PayrollRunRepository payrollRunRepository;
    private final BarberRepository barberRepository;
    private final StaffEconomicsService staffEconomicsService;

    @Data
    @Builder
    public static class PayrollLineDto {
        private UUID id;
        private UUID barberId;
        private String barberName;
        private String compensationType;
        private BigDecimal revenueEtb;
        private BigDecimal commissionEtb;
        private BigDecimal salaryEtb;
        private BigDecimal chairRentEtb;
        private BigDecimal adjustmentEtb;
        private BigDecimal shopShareEtb;
        private BigDecimal amountEtb;
        private String notes;
    }

    @Data
    @Builder
    public static class PayrollRunDto {
        private UUID id;
        private UUID organizationId;
        private UUID branchId;
        private LocalDate periodStart;
        private LocalDate periodEnd;
        private String status;
        private boolean locked;
        private BigDecimal totalEtb;
        private BigDecimal totalCommissionEtb;
        private BigDecimal totalSalaryEtb;
        private BigDecimal totalChairRentEtb;
        private BigDecimal totalAdjustmentsEtb;
        private ZonedDateTime createdAt;
        private ZonedDateTime approvedAt;
        private ZonedDateTime paidAt;
        private ZonedDateTime lockedAt;
        private List<PayrollLineDto> lines;
    }

    @Transactional(readOnly = true)
    public List<PayrollRunDto> listRuns(UUID branchId) {
        return payrollRunRepository.findByBranchIdOrderByCreatedAtDesc(branchId).stream()
                .map(this::toDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public PayrollRunDto getRun(UUID runId) {
        return toDto(requireRun(runId));
    }

    /**
     * Period → Calculate: create a DRAFT run from staff economics.
     * Refuses overlapping APPROVED/PAID (locked) periods.
     */
    @Transactional
    public PayrollRunDto createRun(Branch branch, LocalDate periodStart, LocalDate periodEnd) {
        validatePeriod(periodStart, periodEnd);
        assertNoLockedOverlap(branch.getId(), periodStart, periodEnd);

        PayrollRun run = PayrollRun.builder()
                .organization(branch.getOrganization())
                .branch(branch)
                .periodStart(periodStart)
                .periodEnd(periodEnd)
                .status("DRAFT")
                .totalEtb(BigDecimal.ZERO)
                .lines(new ArrayList<>())
                .build();

        populateLines(run, Map.of());
        return toDto(payrollRunRepository.save(run));
    }

    /**
     * Recalculate economics into an existing DRAFT only.
     * Preserves per-barber adjustments. Never touches APPROVED/PAID.
     */
    @Transactional
    public PayrollRunDto recalculate(UUID runId) {
        PayrollRun run = requireRun(runId);
        requireDraftEditable(run);

        Map<UUID, BigDecimal> adjustments = new HashMap<>();
        Map<UUID, String> adjustmentNotes = new HashMap<>();
        if (run.getLines() != null) {
            for (PayrollRunLine line : run.getLines()) {
                if (line.getBarber() == null) continue;
                UUID barberId = line.getBarber().getId();
                adjustments.put(barberId, nz(line.getAdjustmentEtb()));
                if (line.getNotes() != null && !line.getNotes().isBlank()) {
                    adjustmentNotes.put(barberId, line.getNotes());
                }
            }
        }
        run.getLines().clear();
        populateLines(run, adjustments);
        for (PayrollRunLine line : run.getLines()) {
            if (line.getBarber() == null) continue;
            String note = adjustmentNotes.get(line.getBarber().getId());
            if (note != null) {
                line.setNotes(note);
            }
        }
        return toDto(payrollRunRepository.save(run));
    }

    @Transactional
    public PayrollRunDto adjustLine(UUID runId, UUID lineId, BigDecimal adjustmentEtb, String notes) {
        PayrollRun run = requireRun(runId);
        requireDraftEditable(run);

        PayrollRunLine line = run.getLines().stream()
                .filter(l -> l.getId().equals(lineId))
                .findFirst()
                .orElseThrow(() -> new IllegalArgumentException("Payroll line not found"));

        BigDecimal adjustment = adjustmentEtb != null
                ? adjustmentEtb.setScale(2, RoundingMode.HALF_UP)
                : BigDecimal.ZERO;
        line.setAdjustmentEtb(adjustment);
        line.setAmountEtb(baseAmount(line).add(adjustment).setScale(2, RoundingMode.HALF_UP));
        if (notes != null) {
            line.setNotes(notes.isBlank() ? null : notes.trim());
        }
        recomputeTotal(run);
        return toDto(payrollRunRepository.save(run));
    }

    @Transactional
    public PayrollRunDto approve(UUID runId) {
        PayrollRun run = requireRun(runId);
        if (!"DRAFT".equals(run.getStatus())) {
            throw new IllegalStateException("Only DRAFT runs can be approved. Current: " + run.getStatus());
        }
        run.setStatus("APPROVED");
        run.setApprovedAt(ZonedDateTime.now());
        return toDto(payrollRunRepository.save(run));
    }

    /**
     * Pay → Lock. Once PAID, amounts are frozen — no recalculation or adjustments.
     */
    @Transactional
    public PayrollRunDto markPaid(UUID runId) {
        PayrollRun run = requireRun(runId);
        if (!"APPROVED".equals(run.getStatus())) {
            throw new IllegalStateException("Only APPROVED runs can be marked paid. Current: " + run.getStatus());
        }
        ZonedDateTime now = ZonedDateTime.now();
        run.setStatus("PAID");
        run.setPaidAt(now);
        run.setLockedAt(now);
        return toDto(payrollRunRepository.save(run));
    }

    @Transactional(readOnly = true)
    public PayrollRun requireRun(UUID runId) {
        return payrollRunRepository.findById(runId)
                .orElseThrow(() -> new IllegalArgumentException("Payroll run not found"));
    }

    private void populateLines(PayrollRun run, Map<UUID, BigDecimal> preservedAdjustments) {
        ZoneId zone = ZoneId.systemDefault();
        ZonedDateTime start = run.getPeriodStart().atStartOfDay(zone);
        ZonedDateTime end = run.getPeriodEnd().plusDays(1).atStartOfDay(zone);

        List<Barber> barbers = barberRepository.findByBranchId(run.getBranch().getId());
        BigDecimal total = BigDecimal.ZERO;

        for (Barber barber : barbers) {
            StaffEconomicsService.StaffPayoutReport report =
                    staffEconomicsService.calculatePayout(barber.getId(), start, end);

            BigDecimal adjustment = preservedAdjustments.getOrDefault(barber.getId(), BigDecimal.ZERO)
                    .setScale(2, RoundingMode.HALF_UP);
            BigDecimal base = nz(report.getCalculatedPayout()).setScale(2, RoundingMode.HALF_UP);
            BigDecimal amount = base.add(adjustment).setScale(2, RoundingMode.HALF_UP);

            PayrollRunLine line = PayrollRunLine.builder()
                    .run(run)
                    .barber(barber)
                    .compensationType(report.getCompensationType())
                    .revenueEtb(nz(report.getTotalRevenueGenerated()))
                    .commissionEtb(nz(report.getCommissionEtb()))
                    .salaryEtb(nz(report.getSalaryEtb()))
                    .chairRentEtb(nz(report.getChairRentEtb()))
                    .adjustmentEtb(adjustment)
                    .shopShareEtb(nz(report.getShopNetShare()))
                    .amountEtb(amount)
                    .notes(report.getCompensationType())
                    .build();
            run.getLines().add(line);
            total = total.add(amount);
        }
        run.setTotalEtb(total.setScale(2, RoundingMode.HALF_UP));
    }

    private void recomputeTotal(PayrollRun run) {
        BigDecimal total = run.getLines().stream()
                .map(l -> nz(l.getAmountEtb()))
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        run.setTotalEtb(total.setScale(2, RoundingMode.HALF_UP));
    }

    private static BigDecimal baseAmount(PayrollRunLine line) {
        // amount was base + adjustment; recover base from stored components when possible
        String type = line.getCompensationType();
        if ("CHAIR_RENTAL".equals(type)) {
            return nz(line.getRevenueEtb());
        }
        return nz(line.getCommissionEtb()).add(nz(line.getSalaryEtb()));
    }

    private void requireDraftEditable(PayrollRun run) {
        if (run.isLocked() || "PAID".equals(run.getStatus())) {
            throw new IllegalStateException(
                    "Payroll run is locked (PAID). Recalculation and adjustments are not allowed.");
        }
        if (!"DRAFT".equals(run.getStatus())) {
            throw new IllegalStateException(
                    "Only DRAFT runs can be recalculated or adjusted. Current: " + run.getStatus());
        }
    }

    private void assertNoLockedOverlap(UUID branchId, LocalDate periodStart, LocalDate periodEnd) {
        List<PayrollRun> overlaps = payrollRunRepository.findLockedOverlapping(branchId, periodStart, periodEnd);
        if (!overlaps.isEmpty()) {
            PayrollRun hit = overlaps.get(0);
            throw new IllegalStateException(
                    "Period overlaps a locked payroll run (" + hit.getStatus() + " "
                            + hit.getPeriodStart() + " → " + hit.getPeriodEnd()
                            + "). Paid/approved periods cannot be silently regenerated.");
        }
    }

    private static void validatePeriod(LocalDate periodStart, LocalDate periodEnd) {
        if (periodStart == null || periodEnd == null) {
            throw new IllegalArgumentException("periodStart and periodEnd are required");
        }
        if (periodEnd.isBefore(periodStart)) {
            throw new IllegalArgumentException("periodEnd must be on or after periodStart");
        }
    }

    private PayrollRunDto toDto(PayrollRun run) {
        List<PayrollLineDto> lines = run.getLines() == null ? List.of() : run.getLines().stream()
                .map(line -> PayrollLineDto.builder()
                        .id(line.getId())
                        .barberId(line.getBarber() != null ? line.getBarber().getId() : null)
                        .barberName(line.getBarber() != null ? line.getBarber().getFullName() : null)
                        .compensationType(line.getCompensationType() != null
                                ? line.getCompensationType()
                                : line.getNotes())
                        .revenueEtb(nz(line.getRevenueEtb()))
                        .commissionEtb(nz(line.getCommissionEtb()))
                        .salaryEtb(nz(line.getSalaryEtb()))
                        .chairRentEtb(nz(line.getChairRentEtb()))
                        .adjustmentEtb(nz(line.getAdjustmentEtb()))
                        .shopShareEtb(nz(line.getShopShareEtb()))
                        .amountEtb(nz(line.getAmountEtb()))
                        .notes(line.getNotes())
                        .build())
                .toList();

        BigDecimal totalCommission = lines.stream().map(PayrollLineDto::getCommissionEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal totalSalary = lines.stream().map(PayrollLineDto::getSalaryEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal totalChair = lines.stream().map(PayrollLineDto::getChairRentEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        BigDecimal totalAdj = lines.stream().map(PayrollLineDto::getAdjustmentEtb)
                .reduce(BigDecimal.ZERO, BigDecimal::add);

        return PayrollRunDto.builder()
                .id(run.getId())
                .organizationId(run.getOrganization() != null ? run.getOrganization().getId() : null)
                .branchId(run.getBranch() != null ? run.getBranch().getId() : null)
                .periodStart(run.getPeriodStart())
                .periodEnd(run.getPeriodEnd())
                .status(run.getStatus())
                .locked(run.isLocked())
                .totalEtb(nz(run.getTotalEtb()))
                .totalCommissionEtb(totalCommission.setScale(2, RoundingMode.HALF_UP))
                .totalSalaryEtb(totalSalary.setScale(2, RoundingMode.HALF_UP))
                .totalChairRentEtb(totalChair.setScale(2, RoundingMode.HALF_UP))
                .totalAdjustmentsEtb(totalAdj.setScale(2, RoundingMode.HALF_UP))
                .createdAt(run.getCreatedAt())
                .approvedAt(run.getApprovedAt())
                .paidAt(run.getPaidAt())
                .lockedAt(run.getLockedAt())
                .lines(lines)
                .build();
    }

    private static BigDecimal nz(BigDecimal v) {
        return v != null ? v : BigDecimal.ZERO;
    }
}
