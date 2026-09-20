import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/models.dart';
import '../api_result.dart';
import '../api_service.dart';

/// Admin / ERP API endpoints not yet in [ApiService].
abstract final class AdminApi {
  static Future<CrmCustomerProfile?> getCrmCustomer(String customerId) async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/crm/customers/$customerId'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return CrmCustomerProfile.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<CrmSegment>> getCrmSegments() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/crm/segments'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => CrmSegment.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<BranchPnL?> getBranchPnl(String branchId, DateTime start, DateTime end) async {
    final startStr = start.toIso8601String().split('T').first;
    final endStr = end.toIso8601String().split('T').first;
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/finance/branches/$branchId/pnl?start=$startStr&end=$endStr'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return BranchPnL.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<FinanceSummary?> getFinanceSummary(DateTime start, DateTime end) async {
    final startStr = start.toIso8601String().split('T').first;
    final endStr = end.toIso8601String().split('T').first;
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/finance/summary?start=$startStr&end=$endStr'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return FinanceSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<BranchOption>> updateErpBranch({
    required String branchId,
    required String name,
    required String area,
    required String locationCity,
    int chairsCount = 4,
    bool active = true,
    double? latitude,
    double? longitude,
    bool clearCoordinates = false,
  }) async {
    final res = await ApiService.send(
      (headers) => http.put(
        Uri.parse('${ApiService.baseUrl}/admin/erp/branches/$branchId'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'area': area,
          'locationCity': locationCity,
          'chairsCount': chairsCount,
          'active': active,
          if (clearCoordinates) 'clearCoordinates': true,
          if (!clearCoordinates && latitude != null) 'latitude': latitude,
          if (!clearCoordinates && longitude != null) 'longitude': longitude,
        }),
      ),
    );
    return parseJsonResult(res, BranchOption.fromJson);
  }

  static Future<ApiResult<void>> deleteErpRole(String roleId) async {
    final res = await ApiService.send(
      (headers) => http.delete(Uri.parse('${ApiService.baseUrl}/admin/erp/roles/$roleId'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<CashDrawerStatus>> closeCashDrawer({
    String? drawerId,
    String? branchId,
    required double closingBalanceEtb,
    String? notes,
  }) {
    return ApiService.closeCashDrawer(
      drawerId: drawerId,
      branchId: branchId,
      actualCountEtb: closingBalanceEtb,
      notes: notes,
    );
  }

  static Future<List<PaymentTransactionSummary>> listPaymentTransactions() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/payment/transactions'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((t) => PaymentTransactionSummary.fromJson(t as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<void>> refundPayment(String transactionId, {String? reason}) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/payment/$transactionId/refund'),
        headers: headers,
        body: jsonEncode({if (reason != null) 'reason': reason}),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<SaasSubscription?> getSaasSubscription() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/saas/subscription'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return SaasSubscription.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<SaasUsageReport?> getSaasUsage() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/saas/usage'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return SaasUsageReport.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<SaasInvoice>> getSaasInvoices() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/saas/invoices'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((i) => SaasInvoice.fromJson(i as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<PaymentInitiation?> saasCheckout({required String planId, required String customerEmail}) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/saas/checkout'),
        headers: headers,
        body: jsonEncode({'planId': planId, 'customerEmail': customerEmail}),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return PaymentInitiation.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<String?> queryOwnerAssistant(String prompt) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/ai/owner-query'),
        headers: headers,
        body: jsonEncode({'prompt': prompt}),
      ),
    );
    if (res != null && res.statusCode == 200) {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      return body['answer'] as String?;
    }
    return null;
  }

  static Future<BranchUtilization?> getBranchUtilization(String branchId) async {
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/operations/branches/$branchId/utilization'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return BranchUtilization.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<ShiftTemplate>> listShiftTemplates(String branchId) async {
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/operations/branches/$branchId/shift-templates'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((t) => ShiftTemplate.fromJson(t as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<void>> assignChair(String chairId, String barberId) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/operations/chairs/$chairId/assign'),
        headers: headers,
        body: jsonEncode({'barberId': barberId}),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<void>> unassignChair(String chairId) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/operations/chairs/$chairId/unassign'),
        headers: headers,
      ),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<void>> applyShiftTemplate(String templateId, String barberId) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/operations/shift-templates/$templateId/apply/$barberId'),
        headers: headers,
      ),
    );
    return parseVoidResult(res);
  }

  static Future<List<ExpenseItem>> listExpenses(DateTime start, DateTime end) async {
    final startStr = start.toIso8601String().split('T').first;
    final endStr = end.toIso8601String().split('T').first;
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/finance/expenses?start=$startStr&end=$endStr'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => ExpenseItem.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<ExpenseItem>> createExpense({
    required String category,
    required String description,
    required double amountEtb,
    required String expenseDate,
  }) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/finance/expenses'),
        headers: headers,
        body: jsonEncode({
          'category': category,
          'description': description,
          'amountEtb': amountEtb,
          'expenseDate': expenseDate,
          'taxDeductible': true,
        }),
      ),
    );
    return parseJsonResult(res, ExpenseItem.fromJson);
  }

  static Future<List<TaxFilingItem>> listTaxFilings() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/finance/tax-filings'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => TaxFilingItem.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<TaxFilingItem>> prepareTaxFiling(DateTime start, DateTime end) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/finance/tax-filings/prepare'),
        headers: headers,
        body: jsonEncode({
          'periodStart': start.toIso8601String().split('T').first,
          'periodEnd': end.toIso8601String().split('T').first,
        }),
      ),
    );
    return parseJsonResult(res, TaxFilingItem.fromJson);
  }

  static Future<ApiResult<TaxFilingItem>> markTaxFiled(String id) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/finance/tax-filings/$id/file'),
        headers: headers,
      ),
    );
    return parseJsonResult(res, TaxFilingItem.fromJson);
  }

  static Future<DemandForecastDto?> getDemandForecast({int lookbackDays = 28}) async {
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/analytics/demand?lookbackDays=$lookbackDays'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return DemandForecastDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<MarketingRuleDto>> listMarketingRules() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/marketing/rules'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => MarketingRuleDto.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<MarketingRuleDto>> createMarketingRule(Map<String, dynamic> body) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/marketing/rules'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    return parseJsonResult(res, MarketingRuleDto.fromJson);
  }

  static Future<ApiResult<MarketingRuleDto>> updateMarketingRule(String id, Map<String, dynamic> body) async {
    final res = await ApiService.send(
      (headers) => http.put(
        Uri.parse('${ApiService.baseUrl}/marketing/rules/$id'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    return parseJsonResult(res, MarketingRuleDto.fromJson);
  }

  static Future<ApiResult<void>> deleteMarketingRule(String id) async {
    final res = await ApiService.send(
      (headers) => http.delete(
        Uri.parse('${ApiService.baseUrl}/marketing/rules/$id'),
        headers: headers,
      ),
    );
    return parseVoidResult(res);
  }

  static Future<List<PricingRuleDto>> listPricingRules() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/pricing/rules'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => PricingRuleDto.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<PricingRuleDto>> createPricingRule(Map<String, dynamic> body) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/pricing/rules'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    return parseJsonResult(res, PricingRuleDto.fromJson);
  }

  static Future<ApiResult<PricingRuleDto>> updatePricingRule(String id, Map<String, dynamic> body) async {
    final res = await ApiService.send(
      (headers) => http.put(
        Uri.parse('${ApiService.baseUrl}/pricing/rules/$id'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    return parseJsonResult(res, PricingRuleDto.fromJson);
  }

  static Future<ApiResult<void>> deletePricingRule(String id) async {
    final res = await ApiService.send(
      (headers) => http.delete(
        Uri.parse('${ApiService.baseUrl}/pricing/rules/$id'),
        headers: headers,
      ),
    );
    return parseVoidResult(res);
  }
}
