package com.barbershop.analytics;

import java.util.List;

/**
 * Explicit product boundary for shop finance.
 * <p>
 * This is operational money visibility for a barbershop — not a full accounting
 * package, not a general ledger, and not a government tax-authority integration.
 */
public final class FinanceModuleScope {

    public static final List<String> IN_SCOPE = List.of(
            "Revenue",
            "Expenses",
            "Payments",
            "Refunds",
            "Commissions",
            "Payroll",
            "Branch profitability",
            "Cash reconciliation",
            "Tax-related records",
            "Financial reports"
    );

    /**
     * Surfaces that live beside finance but are intentionally not “books”:
     * SaaS billing, inventory valuation, AR/AP ledgers, bank sync, etc.
     */
    public static final List<String> OUT_OF_SCOPE = List.of(
            "Full double-entry accounting / general ledger",
            "Accounts receivable or payable ledgers",
            "Bank feed sync or chart of accounts",
            "External government tax e-filing (ERCA / eTax / similar)"
    );

    /** False until a real tax-authority API integration exists. */
    public static final boolean EXTERNAL_TAX_FILING_SUPPORTED = false;

    public static final String EXTERNAL_TAX_FILING_NOTE =
            "Tax records are internal bookkeeping only. Preparing or marking a record "
                    + "as filed does not submit anything to a tax authority. "
                    + "External e-filing is unsupported until a government integration is available.";

    public static final String MODULE_SUMMARY =
            "Shop finance covers revenue, expenses, payments, refunds, commissions, payroll, "
                    + "branch profitability, cash reconciliation, tax-related records, and reports. "
                    + "It is not a full accounting package.";

    private FinanceModuleScope() {}

    public static ScopeResponse snapshot() {
        return new ScopeResponse(
                MODULE_SUMMARY,
                IN_SCOPE,
                OUT_OF_SCOPE,
                EXTERNAL_TAX_FILING_SUPPORTED,
                EXTERNAL_TAX_FILING_NOTE
        );
    }

    public record ScopeResponse(
            String summary,
            List<String> inScope,
            List<String> outOfScope,
            boolean externalTaxFilingSupported,
            String externalTaxFilingNote
    ) {}
}
