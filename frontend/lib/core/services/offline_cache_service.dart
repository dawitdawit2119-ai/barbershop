import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

/// Helper to generate a random RFC4122 v4 UUID string.
String generateUuidV4() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Lightweight offline cache for barber workspace data.
/// Stores today's appointments and sync queue until connectivity returns.
class OfflineCacheService {
  static const _appointmentsKey = 'offline_barber_appointments';
  static const _syncQueueKey = 'offline_sync_queue';

  static Future<void> cacheAppointments(List<Map<String, dynamic>> appointments) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_appointmentsKey, jsonEncode(appointments));
  }

  static Future<List<Map<String, dynamic>>> readCachedAppointments() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_appointmentsKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// Enqueues an offline mutation formatted according to the standard OfflineOperationRequest schema:
  /// - operationId (UUID)
  /// - deviceId
  /// - userId
  /// - timestamp
  /// - operationType
  /// - payload
  static Future<void> enqueueSync(Map<String, dynamic> action) async {
    final prefs = await SharedPreferences.getInstance();
    final queue = await readSyncQueue();

    final rawType = action['operationType'] as String? ?? action['type'] as String? ?? 'UPDATE_STATUS';
    final operationType = rawType.toUpperCase().replaceAll('-', '_');

    final operationId = action['operationId'] as String? ?? generateUuidV4();
    final deviceId = action['deviceId'] as String? ?? 'flutter-device-1';
    final userId = action['userId'] as String? ?? '00000000-0000-0000-0000-000000000000';
    final timestamp = action['timestamp'] as String? ?? DateTime.now().toUtc().toIso8601String();

    // Extract payload data
    Map<String, dynamic> payload;
    if (action.containsKey('payload') && action['payload'] is Map) {
      payload = Map<String, dynamic>.from(action['payload'] as Map);
    } else {
      payload = Map<String, dynamic>.from(action);
      payload.removeWhere((k, _) => ['operationId', 'deviceId', 'userId', 'timestamp', 'operationType', 'type', 'queuedAt', 'attempts'].contains(k));
    }

    final item = {
      'operationId': operationId,
      'deviceId': deviceId,
      'userId': userId,
      'timestamp': timestamp,
      'operationType': operationType,
      'payload': payload,
      'queuedAt': DateTime.now().toUtc().toIso8601String(),
      'attempts': action['attempts'] ?? 0,
    };

    queue.add(item);
    await prefs.setString(_syncQueueKey, jsonEncode(queue));
  }

  static Future<List<Map<String, dynamic>>> readSyncQueue() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_syncQueueKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<void> clearSyncQueue() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_syncQueueKey);
  }

  static Future<void> replaceSyncQueue(List<Map<String, dynamic>> queue) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_syncQueueKey, jsonEncode(queue));
  }

  static const _failedKey = 'offline_sync_failed';

  static Future<void> appendFailedActions(List<Map<String, dynamic>> failed) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = await readFailedActions();
    existing.addAll(failed);
    await prefs.setString(_failedKey, jsonEncode(existing));
  }

  static Future<List<Map<String, dynamic>>> readFailedActions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_failedKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<void> clearFailedActions() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_failedKey);
  }
}
