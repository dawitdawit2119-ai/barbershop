import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/auth_session.dart';
import '../../models/models.dart';
import '../api_result.dart';
import '../api_service.dart';

abstract final class PlatformApi {
  static Future<List<PlatformTenant>> listTenants() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/platform/tenants'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((t) => PlatformTenant.fromJson(t as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<PlatformTenantDetail?> getTenant(String organizationId) async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/platform/tenants/$organizationId'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return PlatformTenantDetail.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<PlatformTenantDetail>> createTenant({
    required String organizationName,
    required String branchName,
    required String area,
    required String ownerEmail,
    required String ownerPassword,
    String? planId,
  }) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/platform/tenants'),
        headers: headers,
        body: jsonEncode({
          'organizationName': organizationName,
          'branchName': branchName,
          'area': area,
          'ownerEmail': ownerEmail,
          'ownerPassword': ownerPassword,
          if (planId != null) 'planId': planId,
        }),
      ),
    );
    return parseJsonResult(res, PlatformTenantDetail.fromJson);
  }

  static Future<ApiResult<PlatformTenantDetail>> updateTenantSubscription({
    required String organizationId,
    String? planId,
    String? status,
    int? extendTrialDays,
  }) async {
    final res = await ApiService.send(
      (headers) => http.patch(
        Uri.parse('${ApiService.baseUrl}/platform/tenants/$organizationId/subscription'),
        headers: headers,
        body: jsonEncode({
          if (planId != null && planId.isNotEmpty) 'planId': planId,
          if (status != null && status.isNotEmpty) 'status': status,
          if (extendTrialDays != null && extendTrialDays > 0) 'extendTrialDays': extendTrialDays,
        }),
      ),
    );
    return parseJsonResult(res, PlatformTenantDetail.fromJson);
  }

  static Future<List<PlatformAuditEntry>> listPlatformAudit() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/platform/audit'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => PlatformAuditEntry.fromJson(e as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<Map<String, dynamic>>> listTenantUsers(String organizationId) async {
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/platform/tenants/$organizationId/users'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return (jsonDecode(res.body) as List<dynamic>).cast<Map<String, dynamic>>();
    }
    return [];
  }

  static Future<AuthSession?> impersonate({
    required String organizationId,
    String? targetUserId,
    String? targetEmail,
  }) async {
    final res = await ApiService.send(
      (headers) => http.post(
        Uri.parse('${ApiService.baseUrl}/platform/tenants/$organizationId/impersonate'),
        headers: headers,
        body: jsonEncode({
          if (targetUserId != null) 'targetUserId': targetUserId,
          if (targetEmail != null) 'targetEmail': targetEmail,
        }),
      ),
    );
    if (res == null || res.statusCode != 200) return null;
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AuthSession(
      token: body['token']?.toString() ?? '',
      userId: body['targetUserId']?.toString() ?? '',
      email: body['targetEmail']?.toString() ?? '',
      role: body['targetRole']?.toString() ?? '',
      organizationId: body['organizationId']?.toString(),
    );
  }
}
