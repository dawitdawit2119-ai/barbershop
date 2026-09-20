package com.barbershop.accounting;

import com.barbershop.analytics.FinanceModuleScope;
import com.barbershop.analytics.FinancePeriodAggregator;
import com.barbershop.domain.Branch;
import com.barbershop.domain.Expense;
import com.barbershop.domain.Organization;
import com.barbershop.domain.TaxFiling;
import com.barbershop.organization.TenantAccessService;
import com.barbershop.repository.ExpenseRepository;
import com.barbershop.repository.OrganizationRepository;
import com.barbershop.repository.TaxFilingRepository;
import com.barbershop.security.AuthenticatedUser;
import com.barbershop.settings.SettingsService;
import lombok.Builder;
import lombok.Data;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class ExpenseService {

    private final ExpenseRepository expenseRepository;
    private final TaxFilingRepository taxFilingRepository;
    private final OrganizationRepository organizationRepository;
    private final FinancePeriodAggregator financePeriodAggregator;
    private final TenantAccessService tenantAccessService;
    private final SettingsService settingsService;

    @Data
    @Builder
    public static class ExpenseDto {
        private UUID id;
        private UUID branchId;
        private String category;
        private String description;
        private BigDecimal amountEtb;
        private LocalDate expenseDate;
        private boolean taxDeductible;
        private String receiptUrl;
    }

    @Data
    public static class ExpenseRequest {
        private UUID branchId;
        private String category;
        private String description;
        private BigDecimal amountEtb;
        private LocalDate expenseDate;
        private Boolean taxDeductible;
        private String receiptUrl;
    }

    @Data
    @Builder
    public static class TaxFilingDto {
        private UUID id;
        private LocalDate periodStart;
        private LocalDate periodEnd;
        private BigDecimal taxableRevenueEtb;
        private BigDecimal taxCollectedEtb;
        private BigDecimal deductibleExpensesEtb;
        private BigDecimal taxDueEtb;
        /** DRAFT or FILED — FILED means internally recorded, not submitted to a tax authority. */
        private String status;
        private ZonedDateTime filedAt;
        private String notes;
        /** Always false until a government tax API integration exists. */
        private boolean externalFilingSupported;
        private String externalFilingNote;
    }

    @Transactional(readOnly = true)
    public List<ExpenseDto> list(AuthenticatedUser user, LocalDate start, LocalDate end) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        return expenseRepository.findByOrganizationIdAndExpenseDateBetweenOrderByExpenseDateDesc(orgId, start, end)
                .stream().map(this::toDto).toList();
    }

    @Transactional
    public ExpenseDto create(AuthenticatedUser user, ExpenseRequest request) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        Organization org = organizationRepository.findById(orgId).orElseThrow();
        Branch branch = null;
        if (request.getBranchId() != null) {
            branch = tenantAccessService.requireBranchAccess(user, request.getBranchId());
        }
        if (request.getAmountEtb() == null || request.getAmountEtb().compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("amountEtb must be positive");
        }
        Expense expense = Expense.builder()
                .organization(org)
                .branch(branch)
                .category(require(request.getCategory(), "category"))
                .description(request.getDescription())
                .amountEtb(request.getAmountEtb())
                .expenseDate(request.getExpenseDate() != null ? request.getExpenseDate() : LocalDate.now())
                .taxDeductible(request.getTaxDeductible() == null || request.getTaxDeductible())
                .receiptUrl(request.getReceiptUrl())
                .createdBy(user.getUserId())
                .build();
        return toDto(expenseRepository.save(expense));
    }

    @Transactional
    public void delete(AuthenticatedUser user, UUID expenseId) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        Expense expense = expenseRepository.findById(expenseId)
                .orElseThrow(() -> new IllegalArgumentException("Expense not found"));
        if (!expense.getOrganization().getId().equals(orgId)) {
            throw new org.springframework.security.access.AccessDeniedException("Expense belongs to another organization");
        }
        expenseRepository.delete(expense);
    }

    @Transactional(readOnly = true)
    public List<TaxFilingDto> listFilings(AuthenticatedUser user) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        return taxFilingRepository.findByOrganizationIdOrderByPeriodEndDesc(orgId).stream()
                .map(this::toFilingDto)
                .toList();
    }

    @Transactional
    public TaxFilingDto prepareFiling(AuthenticatedUser user, LocalDate start, LocalDate end) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        Organization org = organizationRepository.findById(orgId).orElseThrow();

        var sales = financePeriodAggregator.aggregateOrganizationSales(
                orgId,
                FinancePeriodAggregator.toInclusiveStart(start),
                FinancePeriodAggregator.toExclusiveEnd(end));

        BigDecimal deductible = financePeriodAggregator.deductibleExpenses(orgId, start, end);
        BigDecimal taxRate = settingsService.getTaxRatePercent(orgId);
        BigDecimal estimatedFromRate = sales.getNetRevenueEtb()
                .multiply(taxRate).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP)
                .subtract(deductible.multiply(taxRate).divide(BigDecimal.valueOf(100), 2, RoundingMode.HALF_UP))
                .max(BigDecimal.ZERO);
        BigDecimal taxDue = sales.getTaxEtb().max(estimatedFromRate);

        TaxFiling filing = TaxFiling.builder()
                .organization(org)
                .periodStart(start)
                .periodEnd(end)
                .taxableRevenueEtb(sales.getNetRevenueEtb())
                .taxCollectedEtb(sales.getTaxEtb())
                .deductibleExpensesEtb(deductible)
                .taxDueEtb(taxDue.setScale(2, RoundingMode.HALF_UP))
                .status("DRAFT")
                .notes("Internal tax record prepared from finance period totals. "
                        + FinanceModuleScope.EXTERNAL_TAX_FILING_NOTE)
                .build();
        return toFilingDto(taxFilingRepository.save(filing));
    }

    /**
     * Marks an internal tax record as recorded for the shop's books.
     * Does not submit to any tax authority — external e-filing is unsupported.
     */
    @Transactional
    public TaxFilingDto markFiled(AuthenticatedUser user, UUID filingId) {
        UUID orgId = tenantAccessService.requireOrganizationId(user);
        TaxFiling filing = taxFilingRepository.findById(filingId)
                .orElseThrow(() -> new IllegalArgumentException("Tax filing not found"));
        if (!filing.getOrganization().getId().equals(orgId)) {
            throw new org.springframework.security.access.AccessDeniedException("Filing belongs to another organization");
        }
        filing.setStatus("FILED");
        filing.setFiledAt(ZonedDateTime.now());
        String prior = filing.getNotes() != null ? filing.getNotes().trim() : "";
        if (!prior.contains("External e-filing is unsupported")) {
            filing.setNotes((prior.isEmpty() ? "" : prior + " ")
                    + FinanceModuleScope.EXTERNAL_TAX_FILING_NOTE);
        }
        return toFilingDto(taxFilingRepository.save(filing));
    }

    private ExpenseDto toDto(Expense e) {
        return ExpenseDto.builder()
                .id(e.getId())
                .branchId(e.getBranch() != null ? e.getBranch().getId() : null)
                .category(e.getCategory())
                .description(e.getDescription())
                .amountEtb(e.getAmountEtb())
                .expenseDate(e.getExpenseDate())
                .taxDeductible(Boolean.TRUE.equals(e.getTaxDeductible()))
                .receiptUrl(e.getReceiptUrl())
                .build();
    }

    private TaxFilingDto toFilingDto(TaxFiling f) {
        return TaxFilingDto.builder()
                .id(f.getId())
                .periodStart(f.getPeriodStart())
                .periodEnd(f.getPeriodEnd())
                .taxableRevenueEtb(f.getTaxableRevenueEtb())
                .taxCollectedEtb(f.getTaxCollectedEtb())
                .deductibleExpensesEtb(f.getDeductibleExpensesEtb())
                .taxDueEtb(f.getTaxDueEtb())
                .status(f.getStatus())
                .filedAt(f.getFiledAt())
                .notes(f.getNotes())
                .externalFilingSupported(FinanceModuleScope.EXTERNAL_TAX_FILING_SUPPORTED)
                .externalFilingNote(FinanceModuleScope.EXTERNAL_TAX_FILING_NOTE)
                .build();
    }

    private String require(String value, String field) {
        if (value == null || value.isBlank()) throw new IllegalArgumentException(field + " is required");
        return value.trim();
    }
}
