package com.barbershop.payroll;

import com.barbershop.domain.Barber;
import com.fasterxml.jackson.annotation.JsonIgnore;
import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "payroll_run_lines")
@JsonIgnoreProperties({"hibernateLazyInitializer", "handler"})
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PayrollRunLine {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @JsonIgnore
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "run_id", nullable = false)
    private PayrollRun run;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "barber_id", nullable = false)
    private Barber barber;

    /** Final payout = base components + adjustment. */
    @Column(name = "amount_etb", nullable = false)
    private BigDecimal amountEtb;

    @Column(name = "compensation_type", length = 32)
    private String compensationType;

    @Column(name = "revenue_etb", nullable = false)
    @Builder.Default
    private BigDecimal revenueEtb = BigDecimal.ZERO;

    @Column(name = "commission_etb", nullable = false)
    @Builder.Default
    private BigDecimal commissionEtb = BigDecimal.ZERO;

    @Column(name = "salary_etb", nullable = false)
    @Builder.Default
    private BigDecimal salaryEtb = BigDecimal.ZERO;

    @Column(name = "chair_rent_etb", nullable = false)
    @Builder.Default
    private BigDecimal chairRentEtb = BigDecimal.ZERO;

    @Column(name = "adjustment_etb", nullable = false)
    @Builder.Default
    private BigDecimal adjustmentEtb = BigDecimal.ZERO;

    @Column(name = "shop_share_etb", nullable = false)
    @Builder.Default
    private BigDecimal shopShareEtb = BigDecimal.ZERO;

    private String notes;
}
