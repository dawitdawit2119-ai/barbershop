package com.barbershop.payment;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.math.BigDecimal;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class TenderLine {
    /** TELEBIRR, CBE_BIRR, CASH, CHAPA, etc. */
    private String method;
    private BigDecimal amount;
}
