import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Backend API endpoints.
///
/// Priority for host / port / scheme:
/// 1. Runtime override saved from the (debug-only) server picker on the login screen
/// 2. Build-time `--dart-define=API_HOST=... --dart-define=API_PORT=... --dart-define=API_SCHEME=...`
/// 3. Defaults: Android emulator → `10.0.2.2`, otherwise `localhost`; scheme `https` in
///    release builds and `http` in debug/profile builds.
///
/// Local Docker maps host port **8090** → container 8080, e.g.
/// `flutter run --dart-define=API_HOST=192.168.1.10 --dart-define=API_PORT=8090`
///
/// Production builds must point at an HTTPS origin:
/// `flutter build apk --dart-define=API_HOST=api.kemekem.et --dart-define=API_PORT=443`
class ApiConfig {
  static const String _prefsHostKey = 'api_host_override';
  static const String _prefsPortKey = 'api_port_override';
  static const String _prefsSchemeKey = 'api_scheme_override';

  static const String _hostDefine = String.fromEnvironment('API_HOST');
  static const int _portDefine = int.fromEnvironment('API_PORT', defaultValue: 8090);
  static const String _schemeDefine = String.fromEnvironment('API_SCHEME');

  static String? _runtimeHost;
  static int? _runtimePort;
  static String? _runtimeScheme;

  /// Runtime overrides are a developer convenience and are ignored in release builds so a
  /// stale preference can never redirect production traffic to a plaintext endpoint.
  static bool get allowRuntimeOverride => !kReleaseMode;

  static Future<void> loadOverrides() async {
    if (!allowRuntimeOverride) return;
    final prefs = await SharedPreferences.getInstance();
    final host = prefs.getString(_prefsHostKey)?.trim();
    final port = prefs.getInt(_prefsPortKey);
    final scheme = prefs.getString(_prefsSchemeKey);
    _runtimeScheme = _normalizeScheme(scheme);
    if (host != null && host.isNotEmpty) {
      // Migrate values like "192.168.1.5:8080" saved into the host field.
      final parsed = parseEndpoint(host, fallbackPort: port ?? _portDefine);
      _runtimeHost = parsed.host.isEmpty ? null : parsed.host;
      _runtimePort = port ?? parsed.port;
      _runtimeScheme ??= parsed.scheme;
      if (_runtimeHost != null && host != _runtimeHost) {
        await prefs.setString(_prefsHostKey, _runtimeHost!);
        await prefs.setInt(_prefsPortKey, _runtimePort!);
      }
    } else {
      _runtimeHost = null;
      _runtimePort = port;
    }
  }

  /// Accepts `10.0.0.5`, `10.0.0.5:8090`, or `https://api.example.com`.
  static Future<void> setRuntimeEndpoint({required String host, int? port}) async {
    if (!allowRuntimeOverride) return;
    final parsed = parseEndpoint(host, fallbackPort: port ?? 8090);
    final prefs = await SharedPreferences.getInstance();
    if (parsed.host.isEmpty) {
      await prefs.remove(_prefsHostKey);
      await prefs.remove(_prefsPortKey);
      await prefs.remove(_prefsSchemeKey);
      _runtimeHost = null;
      _runtimePort = null;
      _runtimeScheme = null;
      return;
    }
    await prefs.setString(_prefsHostKey, parsed.host);
    await prefs.setInt(_prefsPortKey, parsed.port);
    _runtimeHost = parsed.host;
    _runtimePort = parsed.port;
    if (parsed.scheme != null) {
      await prefs.setString(_prefsSchemeKey, parsed.scheme!);
      _runtimeScheme = parsed.scheme;
    } else {
      await prefs.remove(_prefsSchemeKey);
      _runtimeScheme = null;
    }
  }

  static ({String host, int port, String? scheme}) parseEndpoint(String raw, {int fallbackPort = 8090}) {
    var value = raw.trim();
    if (value.isEmpty) return (host: '', port: fallbackPort, scheme: null);

    String? scheme;
    final schemeMatch = RegExp(r'^(https?)://', caseSensitive: false).firstMatch(value);
    if (schemeMatch != null) {
      scheme = schemeMatch.group(1)!.toLowerCase();
      value = value.substring(schemeMatch.end);
    }
    value = value.split('/').first;

    final hostPort = value.split(':');
    if (hostPort.length >= 2) {
      final maybePort = int.tryParse(hostPort.last);
      if (maybePort != null) {
        final hostOnly = hostPort.sublist(0, hostPort.length - 1).join(':');
        return (host: _sanitizeHost(hostOnly), port: maybePort, scheme: scheme);
      }
    }
    // A bare https origin without a port implies 443.
    final port = scheme == 'https' ? 443 : fallbackPort;
    return (host: _sanitizeHost(value), port: port, scheme: scheme);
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

  static String? _normalizeScheme(String? raw) {
    final v = raw?.trim().toLowerCase();
    if (v == 'http' || v == 'https') return v;
    return null;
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

  /// `https` in release builds unless explicitly overridden; `http` while developing.
  static String get scheme {
    if (_runtimeScheme != null) return _runtimeScheme!;
    final defined = _normalizeScheme(_schemeDefine);
    if (defined != null) return defined;
    final fromHost = parseEndpoint(_hostDefine).scheme;
    if (fromHost != null) return fromHost;
    return kReleaseMode ? 'https' : 'http';
  }

  static bool get isSecure => scheme == 'https';

  /// Omit the default port so URLs read naturally (`https://api.kemekem.et/api/v1`).
  static String get _authority {
    final defaultPort = isSecure ? 443 : 80;
    return apiPort == defaultPort ? host : '$host:$apiPort';
  }

  static String get baseUrl => '$scheme://$_authority/api/v1';
  static String get wsUrl => '${isSecure ? 'wss' : 'ws'}://$_authority/api/v1/ws-raw';

  static String get endpointLabel => '$scheme://$_authority';
}
