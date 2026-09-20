import 'json_utils.dart';

class FinanceSummary {
  final double grossRevenueEtb;
  final double netRevenueEtb;
  final double estimatedProfitEtb;
  final double procurementCostsEtb;
  final double operatingExpensesEtb;
  final double taxEtb;
  final List<BranchPnL> branches;

  FinanceSummary({
    required this.grossRevenueEtb,
    required this.netRevenueEtb,
    required this.estimatedProfitEtb,
    required this.procurementCostsEtb,
    this.operatingExpensesEtb = 0,
    this.taxEtb = 0,
    required this.branches,
  });

  factory FinanceSummary.fromJson(Map<String, dynamic> json) {
    return FinanceSummary(
      grossRevenueEtb: numToDouble(json['grossRevenueEtb']),
      netRevenueEtb: numToDouble(json['netRevenueEtb']),
      estimatedProfitEtb: numToDouble(json['estimatedProfitEtb']),
      procurementCostsEtb: numToDouble(json['procurementCostsEtb']),
      operatingExpensesEtb: numToDouble(json['operatingExpensesEtb']),
      taxEtb: numToDouble(json['taxEtb']),
      branches: (json['branches'] as List<dynamic>? ?? [])
          .map((b) => BranchPnL.fromJson(b as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ExpenseItem {
  final String id;
  final String? branchId;
  final String category;
  final String? description;
  final double amountEtb;
  final String expenseDate;
  final bool taxDeductible;

  ExpenseItem({
    required this.id,
    this.branchId,
    required this.category,
    this.description,
    required this.amountEtb,
    required this.expenseDate,
    this.taxDeductible = true,
  });

  factory ExpenseItem.fromJson(Map<String, dynamic> json) {
    return ExpenseItem(
      id: json['id']?.toString() ?? '',
      branchId: json['branchId']?.toString(),
      category: json['category'] ?? 'OTHER',
      description: json['description'] as String?,
      amountEtb: numToDouble(json['amountEtb']),
      expenseDate: json['expenseDate']?.toString() ?? '',
      taxDeductible: json['taxDeductible'] == true,
    );
  }
}

class TaxFilingItem {
  final String id;
  final String periodStart;
  final String periodEnd;
  final double taxableRevenueEtb;
  final double taxCollectedEtb;
  final double deductibleExpensesEtb;
  final double taxDueEtb;
  final String status;
  final bool externalFilingSupported;
  final String? externalFilingNote;

  TaxFilingItem({
    required this.id,
    required this.periodStart,
    required this.periodEnd,
    required this.taxableRevenueEtb,
    required this.taxCollectedEtb,
    required this.deductibleExpensesEtb,
    required this.taxDueEtb,
    required this.status,
    this.externalFilingSupported = false,
    this.externalFilingNote,
  });

  factory TaxFilingItem.fromJson(Map<String, dynamic> json) {
    return TaxFilingItem(
      id: json['id']?.toString() ?? '',
      periodStart: json['periodStart']?.toString() ?? '',
      periodEnd: json['periodEnd']?.toString() ?? '',
      taxableRevenueEtb: numToDouble(json['taxableRevenueEtb']),
      taxCollectedEtb: numToDouble(json['taxCollectedEtb']),
      deductibleExpensesEtb: numToDouble(json['deductibleExpensesEtb']),
      taxDueEtb: numToDouble(json['taxDueEtb']),
      status: json['status'] ?? 'DRAFT',
      externalFilingSupported: json['externalFilingSupported'] == true,
      externalFilingNote: json['externalFilingNote'] as String?,
    );
  }
}

class BranchPnL {
  final String branchId;
  final String branchName;
  final double grossRevenueEtb;
  final double netRevenueEtb;
  final double estimatedProfitEtb;
  final int orderCount;

  BranchPnL({
    required this.branchId,
    required this.branchName,
    required this.grossRevenueEtb,
    required this.netRevenueEtb,
    required this.estimatedProfitEtb,
    required this.orderCount,
  });

  factory BranchPnL.fromJson(Map<String, dynamic> json) {
    return BranchPnL(
      branchId: json['branchId']?.toString() ?? '',
      branchName: json['branchName'] ?? '',
      grossRevenueEtb: numToDouble(json['grossRevenueEtb']),
      netRevenueEtb: numToDouble(json['netRevenueEtb']),
      estimatedProfitEtb: numToDouble(json['estimatedProfitEtb']),
      orderCount: json['orderCount'] ?? 0,
    );
  }
}
