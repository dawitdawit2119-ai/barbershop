package com.barbershop.payroll;

import com.barbershop.domain.Branch;
import com.barbershop.domain.Organization;
import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "payroll_runs")
@JsonIgnoreProperties({"hibernateLazyInitializer", "handler"})
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PayrollRun {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "organization_id", nullable = false)
    private Organization organization;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "branch_id", nullable = false)
    private Branch branch;

    @Column(name = "period_start", nullable = false)
    private LocalDate periodStart;

    @Column(name = "period_end", nullable = false)
    private LocalDate periodEnd;

    /** DRAFT → APPROVED → PAID (PAID is locked). */
    @Column(nullable = false, length = 32)
    private String status;

    @Column(name = "total_etb", nullable = false)
    private BigDecimal totalEtb;

    @Column(name = "created_at", insertable = false, updatable = false)
    private ZonedDateTime createdAt;

    @Column(name = "approved_at")
    private ZonedDateTime approvedAt;

    @Column(name = "paid_at")
    private ZonedDateTime paidAt;

    /** Set when status becomes PAID — run amounts must not be recalculated. */
    @Column(name = "locked_at")
    private ZonedDateTime lockedAt;

    @OneToMany(mappedBy = "run", cascade = CascadeType.ALL, orphanRemoval = true)
    @Builder.Default
    private List<PayrollRunLine> lines = new ArrayList<>();

    public boolean isLocked() {
        return lockedAt != null || "PAID".equals(status);
    }
}
