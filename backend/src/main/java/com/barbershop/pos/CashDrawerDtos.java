package com.barbershop.pos;

import lombok.Builder;
import lombok.Value;

import java.math.BigDecimal;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;

public final class CashDrawerDtos {

    private CashDrawerDtos() {}

    @Value
    @Builder
    public static class DrawerStatus {
        UUID id;
        UUID branchId;
        String status;
        BigDecimal openingBalanceEtb;
        BigDecimal cashSalesEtb;
        BigDecimal cashInEtb;
        BigDecimal cashOutEtb;
        BigDecimal cashRefundsEtb;
        /** opening + sales + in − out − refunds */
        BigDecimal expectedCashEtb;
        /** Physical count at close (null while open). */
        BigDecimal actualCashEtb;
        BigDecimal varianceEtb;
        String closeNotes;
        UUID openedByUserId;
        String openedByName;
        ZonedDateTime openedAt;
        UUID closedByUserId;
        String closedByName;
        ZonedDateTime closedAt;
    }

    @Value
    @Builder
    public static class MovementView {
        UUID id;
        String movementType;
        BigDecimal amountEtb;
        String reason;
        UUID referenceId;
        UUID createdByUserId;
        String createdByName;
        ZonedDateTime createdAt;
    }

    @Value
    @Builder
    public static class DrawerDetail {
        DrawerStatus drawer;
        List<MovementView> movements;
    }
}
