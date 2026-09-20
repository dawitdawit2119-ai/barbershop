import 'dart:io';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

/// Registers a durable device token with the backend for PUSH dispatch.
///
/// Production can swap [_resolveToken] to return an FCM/APNs token once
/// Firebase is configured; until then we persist a stable local token so
/// `/notifications/device-token` and PUSH log fan-out stay exercisable.
class PushNotificationService {
  static const _prefsKey = 'device_push_token';

  static Future<String> _resolveToken() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_prefsKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final generated = 'local-${Platform.operatingSystem}-${Random().nextInt(1 << 32).toRadixString(16)}';
    await prefs.setString(_prefsKey, generated);
    return generated;
  }

  static Future<bool> registerCurrentDevice() async {
    final token = await _resolveToken();
    final platform = Platform.isIOS ? 'IOS' : (Platform.isAndroid ? 'ANDROID' : 'OTHER');
    final result = await ApiService.registerDeviceToken(token: token, platform: platform);
    return result.isSuccess;
  }

  static Future<void> unregisterCurrentDevice() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_prefsKey);
    await ApiService.unregisterDeviceToken(token: token);
  }
}
