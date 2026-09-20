package com.barbershop.pos;

import org.junit.jupiter.api.Test;

import java.math.BigDecimal;

import static org.junit.jupiter.api.Assertions.assertEquals;

class PosCashDrawerExpectedCashTest {

    @Test
    void expectedCash_openingPlusSalesPlusInMinusOutMinusRefunds() {
        PosCashDrawer drawer = PosCashDrawer.builder()
                .openingBalanceEtb(new BigDecimal("500.00"))
                .cashSalesEtb(new BigDecimal("24000.00"))
                .cashInEtb(new BigDecimal("1000.00"))
                .cashOutEtb(new BigDecimal("700.00"))
                .cashRefundsEtb(new BigDecimal("300.00"))
                .status("OPEN")
                .build();

        // 500 + 24000 + 1000 − 700 − 300 = 24500
        assertEquals(0, new BigDecimal("24500.00").compareTo(drawer.expectedCashEtb()));
    }

    @Test
    void variance_actualMinusExpected() {
        PosCashDrawer drawer = PosCashDrawer.builder()
                .openingBalanceEtb(new BigDecimal("500"))
                .cashSalesEtb(new BigDecimal("24000"))
                .cashInEtb(BigDecimal.ZERO)
                .cashOutEtb(BigDecimal.ZERO)
                .cashRefundsEtb(BigDecimal.ZERO)
                .status("OPEN")
                .build();

        BigDecimal expected = drawer.expectedCashEtb(); // 24500
        BigDecimal actual = new BigDecimal("24200");
        BigDecimal variance = actual.subtract(expected);

        assertEquals(0, new BigDecimal("24500").compareTo(expected));
        assertEquals(0, new BigDecimal("-300").compareTo(variance));
    }

    @Test
    void expectedCash_treatsNullComponentsAsZero() {
        PosCashDrawer drawer = PosCashDrawer.builder()
                .openingBalanceEtb(new BigDecimal("100"))
                .status("OPEN")
                .build();

        assertEquals(0, new BigDecimal("100").compareTo(drawer.expectedCashEtb()));
    }
}
