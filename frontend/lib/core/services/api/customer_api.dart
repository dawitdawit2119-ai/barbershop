import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/models.dart';
import '../api_result.dart';
import '../api_service.dart';

/// Customer-facing API endpoints.
abstract final class CustomerApi {
  static Future<HaircutHistoryItem?> getLastCut(String customerId) async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/customers/$customerId/last-cut'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return HaircutHistoryItem.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<ReviewSummary>> getBranchReviews(String branchId) async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/reviews/branch/$branchId/public'), headers: headers),
      auth: false,
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((r) => ReviewSummary.fromJson(r as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<void>> cancelWaitlistForAppointment(String appointmentId) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/features/waitlist/cancel/$appointmentId'),
        headers: headers,
      ),
    );
    return parseVoidResult(res);
  }

  static Future<String?> uploadCustomerHaircutPhoto({
    required String customerId,
    required List<int> fileBytes,
    required String fileName,
  }) =>
      ApiService.uploadHaircutPhoto(customerId: customerId, fileBytes: fileBytes, fileName: fileName);
}
