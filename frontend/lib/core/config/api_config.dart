import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Backend API endpoints.
///
/// Priority for host:
/// 1. Runtime override saved from the login screen (SharedPreferences)
/// 2. Build-time `--dart-define=API_HOST=...`
/// 3. Android emulator → `10.0.2.2`, otherwise `localhost`
///
/// Docker maps host port **8090** → container 8080.
/// On a physical phone use your PC LAN IP + port 8090, e.g.:
/// `flutter run --dart-define=API_HOST=192.168.1.10 --dart-define=API_PORT=8090`
class ApiConfig {
  static const String _prefsHostKey = 'api_host_override';
  static const String _prefsPortKey = 'api_port_override';

  static const String _hostDefine = String.fromEnvironment('API_HOST');
  static const int _portDefine = int.fromEnvironment('API_PORT', defaultValue: 8090);

  static String? _runtimeHost;
  static int? _runtimePort;

  static Future<void> loadOverrides() async {
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString(_prefsHostKey)?.trim();
    final port = prefs.getInt(_prefsPortKey);
    if (host != null && host.isNotEmpty) {
      // Migrate values like "192.168.1.5:8080" saved into the host field.
      final parsed = parseEndpoint(host, fallbackPort: port ?? _portDefine);
      _runtimeHost = parsed.host.isEmpty ? null : parsed.host;
      _runtimePort = port ?? parsed.port;
      if (_runtimeHost != null && host != _runtimeHost) {
        await prefs.setString(_prefsHostKey, _runtimeHost!);
        await prefs.setInt(_prefsPortKey, _runtimePort!);
      }
    } else {
      _runtimeHost = null;
      _runtimePort = port;
    }
  }

  /// Accepts `10.0.0.5`, `10.0.0.5:8090`, or `http://10.0.0.5:8090`.
  static Future<void> setRuntimeEndpoint({required String host, int? port}) async {
    final parsed = parseEndpoint(host, fallbackPort: port ?? 8090);
    final prefs = await SharedPreferences.getInstance();
    if (parsed.host.isEmpty) {
      await prefs.remove(_prefsHostKey);
      await prefs.remove(_prefsPortKey);
      _runtimeHost = null;
      _runtimePort = null;
      return;
    }
    await prefs.setString(_prefsHostKey, parsed.host);
    await prefs.setInt(_prefsPortKey, parsed.port);
    _runtimeHost = parsed.host;
    _runtimePort = parsed.port;
  }

  static ({String host, int port}) parseEndpoint(String raw, {int fallbackPort = 8090}) {
    var value = raw.trim();
    if (value.isEmpty) return (host: '', port: fallbackPort);

    value = value.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
    value = value.split('/').first;

    final hostPort = value.split(':');
    if (hostPort.length >= 2) {
      final maybePort = int.tryParse(hostPort.last);
      if (maybePort != null) {
        final hostOnly = hostPort.sublist(0, hostPort.length - 1).join(':');
        return (host: _sanitizeHost(hostOnly), port: maybePort);
      }
    }
    return (host: _sanitizeHost(value), port: fallbackPort);
  }

  static String _sanitizeHost(String host) {
    var value = host.trim();
    value = value.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
    value = value.split('/').first;
    if (value.contains(':') && !value.startsWith('[')) {
      // IPv4 host:port mistakenly stored in host field
      final parts = value.split(':');
      final maybePort = int.tryParse(parts.last);
      if (maybePort != null && parts.length == 2) {
        return parts.first.trim();
      }
    }
    return value.trim();
  }

  static String get host {
    if (_runtimeHost != null && _runtimeHost!.isNotEmpty) return _runtimeHost!;
    if (_hostDefine.isNotEmpty) return _sanitizeHost(_hostDefine);
    if (Platform.isAndroid) return '10.0.2.2';
    return 'localhost';
  }

  static int get apiPort {
    if (_runtimePort != null) return _runtimePort!;
    if (_hostDefine.contains(':')) {
      final parsed = parseEndpoint(_hostDefine, fallbackPort: _portDefine);
      return parsed.port;
    }
    return _portDefine;
  }

  static String get baseUrl => 'http://$host:$apiPort/api/v1';
  static String get wsUrl => 'ws://$host:$apiPort/api/v1/ws-raw';

  static String get endpointLabel => '$host:$apiPort';
}
