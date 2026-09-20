import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/models.dart';
import '../api_result.dart';
import '../api_service.dart';

abstract final class AuthApi {
  static Future<ApiResult<void>> verifyEmail(String token) async {
    final res = await ApiService.send(
      (headers) => http.get(
        Uri.parse('${ApiService.baseUrl}/auth/verify-email?token=${Uri.encodeComponent(token)}'),
        headers: headers,
      ),
      auth: false,
    );
    return parseVoidResult(res);
  }

  static Future<List<UserAuthSession>> listSessions() async {
    final res = await ApiService.send(
      (headers) => http.get(Uri.parse('${ApiService.baseUrl}/auth/sessions'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => UserAuthSession.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<void>> revokeSession(String sessionId) async {
    final res = await ApiService.send(
      (headers) => http.delete(Uri.parse('${ApiService.baseUrl}/auth/sessions/$sessionId'), headers: headers),
    );
    return parseVoidResult(res);
  }
}
