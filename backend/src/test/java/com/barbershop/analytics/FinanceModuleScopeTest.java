package com.barbershop.analytics;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class FinanceModuleScopeTest {

    @Test
    void snapshot_listsOperationalFinanceAndBlocksExternalFiling() {
        var scope = FinanceModuleScope.snapshot();

        assertTrue(scope.inScope().contains("Revenue"));
        assertTrue(scope.inScope().contains("Expenses"));
        assertTrue(scope.inScope().contains("Payments"));
        assertTrue(scope.inScope().contains("Refunds"));
        assertTrue(scope.inScope().contains("Commissions"));
        assertTrue(scope.inScope().contains("Payroll"));
        assertTrue(scope.inScope().contains("Branch profitability"));
        assertTrue(scope.inScope().contains("Cash reconciliation"));
        assertTrue(scope.inScope().contains("Tax-related records"));
        assertTrue(scope.inScope().contains("Financial reports"));

        assertTrue(scope.outOfScope().stream()
                .anyMatch(s -> s.toLowerCase().contains("government")
                        || s.toLowerCase().contains("e-filing")));
        assertFalse(scope.externalTaxFilingSupported());
        assertEquals(FinanceModuleScope.EXTERNAL_TAX_FILING_NOTE, scope.externalTaxFilingNote());
    }
}
