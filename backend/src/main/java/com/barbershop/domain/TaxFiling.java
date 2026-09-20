package com.barbershop.domain;

import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "tax_filings")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class TaxFiling {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "organization_id", nullable = false)
    private Organization organization;

    @Column(name = "period_start", nullable = false)
    private LocalDate periodStart;

    @Column(name = "period_end", nullable = false)
    private LocalDate periodEnd;

    @Column(name = "taxable_revenue_etb", nullable = false)
    private BigDecimal taxableRevenueEtb;

    @Column(name = "tax_collected_etb", nullable = false)
    private BigDecimal taxCollectedEtb;

    @Column(name = "deductible_expenses_etb", nullable = false)
    private BigDecimal deductibleExpensesEtb;

    @Column(name = "tax_due_etb", nullable = false)
    private BigDecimal taxDueEtb;

    @Column(nullable = false)
    private String status;

    @Column(name = "filed_at")
    private ZonedDateTime filedAt;

    private String notes;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;
}
