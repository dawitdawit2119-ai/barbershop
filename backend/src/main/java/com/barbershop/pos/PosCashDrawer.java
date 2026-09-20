package com.barbershop.pos;

import com.barbershop.domain.Branch;
import com.barbershop.identity.User;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.UUID;

@Entity
@Table(name = "pos_cash_drawers")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class PosCashDrawer {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "branch_id")
    private Branch branch;

    /** User who opened the drawer. */
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id")
    private User user;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "closed_by_user_id")
    private User closedBy;

    @Column(name = "opening_balance_etb", nullable = false)
    private BigDecimal openingBalanceEtb;

    @Column(name = "cash_sales_etb")
    @Builder.Default
    private BigDecimal cashSalesEtb = BigDecimal.ZERO;

    @Column(name = "cash_in_etb", nullable = false)
    @Builder.Default
    private BigDecimal cashInEtb = BigDecimal.ZERO;

    @Column(name = "cash_out_etb", nullable = false)
    @Builder.Default
    private BigDecimal cashOutEtb = BigDecimal.ZERO;

    @Column(name = "cash_refunds_etb", nullable = false)
    @Builder.Default
    private BigDecimal cashRefundsEtb = BigDecimal.ZERO;

    @Column(name = "closing_balance_etb")
    private BigDecimal closingBalanceEtb;

    @Column(name = "variance_etb")
    private BigDecimal varianceEtb;

    @Column(name = "close_notes")
    private String closeNotes;

    @Column(nullable = false)
    private String status; // OPEN, CLOSED

    @Column(name = "opened_at", insertable = false, updatable = false)
    private ZonedDateTime openedAt;

    @Column(name = "closed_at")
    private ZonedDateTime closedAt;

    /**
     * Expected cash in drawer:
     * opening + sales + cash-in − cash-out − refunds
     */
    public BigDecimal expectedCashEtb() {
        return nz(openingBalanceEtb)
                .add(nz(cashSalesEtb))
                .add(nz(cashInEtb))
                .subtract(nz(cashOutEtb))
                .subtract(nz(cashRefundsEtb));
    }

    private static BigDecimal nz(BigDecimal v) {
        return v != null ? v : BigDecimal.ZERO;
    }
}
