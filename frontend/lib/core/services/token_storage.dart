import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/auth_session.dart';

class TokenStorage {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'auth_token';
  static const _refreshTokenKey = 'auth_refresh_token';
  static const _sessionKey = 'auth_session';

  static Future<void> saveSession(AuthSession session) async {
    await _storage.write(key: _tokenKey, value: session.token);
    if (session.refreshToken != null) {
      await _storage.write(key: _refreshTokenKey, value: session.refreshToken);
    }
    await _storage.write(
      key: _sessionKey,
      value: jsonEncode({
        'userId': session.userId,
        'email': session.email,
        'role': session.role,
        'organizationId': session.organizationId,
        'branchId': session.branchId,
        'customerId': session.customerId,
        'barberId': session.barberId,
        'permissions': session.permissions,
      }),
    );
  }

  static Future<String?> readToken() => _storage.read(key: _tokenKey);

  static Future<String?> readRefreshToken() => _storage.read(key: _refreshTokenKey);

  static Future<AuthSession?> readSession() async {
    final token = await readToken();
    final refreshToken = await readRefreshToken();
    final sessionJson = await _storage.read(key: _sessionKey);
    if (token == null || sessionJson == null) return null;

    final data = jsonDecode(sessionJson) as Map<String, dynamic>;
    return AuthSession(
      token: token,
      refreshToken: refreshToken,
      userId: data['userId'] ?? '',
      email: data['email'] ?? '',
      role: data['role'] ?? '',
      organizationId: data['organizationId'],
      branchId: data['branchId'],
      customerId: data['customerId'],
      barberId: data['barberId'],
      permissions: (data['permissions'] as List<dynamic>?)
              ?.map((p) => p.toString())
              .toList() ??
          const [],
    );
  }

  static Future<void> clear() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _sessionKey);
  }
}
