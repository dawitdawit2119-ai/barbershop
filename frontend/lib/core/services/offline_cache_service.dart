import 'dart:async';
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

/// Lightweight offline cache for barber / front-desk workspace data.
/// Stores today's appointments and the mutation queue until connectivity returns.
///
/// Every queued item carries a per-install `deviceId`, the acting `userId` and a UUID
/// `operationId` so the backend batch endpoint can replay it idempotently.
class OfflineCacheService {
  static const _appointmentsKey = 'offline_barber_appointments';
  static const _syncQueueKey = 'offline_sync_queue';
  static const _failedKey = 'offline_sync_failed';
  static const _deviceIdKey = 'offline_device_id';

  /// Set by `AuthState` whenever a session is bound; stamped onto queued operations.
  static String? currentUserId;

  static const _nilUuid = '00000000-0000-0000-0000-000000000000';

  static String? _deviceId;

  /// Serialises all read-modify-write cycles on the queue so two concurrent enqueues
  /// (e.g. a status tap and a checkout finishing together) can never drop an item.
  static Future<void> _lock = Future.value();
  static Future<T> _synchronized<T>(Future<T> Function() action) {
    final completer = Completer<void>();
    final previous = _lock;
    _lock = completer.future;
    return previous.then((_) => action()).whenComplete(completer.complete);
  }

  /// Stable per-install identifier (generated once, kept in preferences).
  static Future<String> deviceId() async {
    if (_deviceId != null) return _deviceId!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_deviceIdKey);
    if (id == null || id.isEmpty) {
      id = 'flutter-${generateUuidV4()}';
      await prefs.setString(_deviceIdKey, id);
    }
    _deviceId = id;
    return id;
  }

  static Future<void> cacheAppointments(List<Map<String, dynamic>> appointments) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_appointmentsKey, jsonEncode(appointments));
  }

  static Future<List<Map<String, dynamic>>> readCachedAppointments() async {
    final prefs = await SharedPreferences.getInstance();
    return _decodeList(prefs.getString(_appointmentsKey));
  }

  /// Enqueues an offline mutation formatted according to the OfflineOperationRequest schema:
  /// operationId (UUID), deviceId, userId, timestamp, operationType, payload.
  ///
  /// Returns the operationId so callers can track / de-duplicate the pending action.
  static Future<String> enqueueSync(Map<String, dynamic> action) async {
    final rawType = action['operationType'] as String? ?? action['type'] as String? ?? 'UPDATE_STATUS';
    final operationType = rawType.toUpperCase().replaceAll('-', '_');

    final operationId = action['operationId'] as String? ?? generateUuidV4();
    final deviceId = action['deviceId'] as String? ?? await OfflineCacheService.deviceId();
    final userId = action['userId'] as String? ?? currentUserId ?? _nilUuid;
    final timestamp = action['timestamp'] as String? ?? DateTime.now().toUtc().toIso8601String();

    Map<String, dynamic> payload;
    if (action.containsKey('payload') && action['payload'] is Map) {
      payload = Map<String, dynamic>.from(action['payload'] as Map);
    } else {
      payload = Map<String, dynamic>.from(action);
      payload.removeWhere((k, _) =>
          ['operationId', 'deviceId', 'userId', 'timestamp', 'operationType', 'type', 'queuedAt', 'attempts'].contains(k));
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

    await _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      final queue = _decodeList(prefs.getString(_syncQueueKey));
      queue.add(item);
      await prefs.setString(_syncQueueKey, jsonEncode(queue));
    });
    return operationId;
  }

  /// True when an operation for [appointmentId] is still waiting to sync (used to disable
  /// the stepper button so a barber cannot enqueue the same transition twice).
  static Future<bool> hasPendingFor(String appointmentId) async {
    final queue = await readSyncQueue();
    return queue.any((item) {
      final payload = item['payload'];
      return payload is Map && payload['appointmentId'] == appointmentId;
    });
  }

  static Future<List<Map<String, dynamic>>> readSyncQueue() async {
    final prefs = await SharedPreferences.getInstance();
    return _decodeList(prefs.getString(_syncQueueKey));
  }

  static Future<void> clearSyncQueue() async {
    await _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_syncQueueKey);
    });
  }

  static Future<void> replaceSyncQueue(List<Map<String, dynamic>> queue) async {
    await _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_syncQueueKey, jsonEncode(queue));
    });
  }

  static Future<void> appendFailedActions(List<Map<String, dynamic>> failed) async {
    if (failed.isEmpty) return;
    await _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      final existing = _decodeList(prefs.getString(_failedKey));
      existing.addAll(failed);
      await prefs.setString(_failedKey, jsonEncode(existing));
    });
  }

  static Future<List<Map<String, dynamic>>> readFailedActions() async {
    final prefs = await SharedPreferences.getInstance();
    return _decodeList(prefs.getString(_failedKey));
  }

  static Future<void> clearFailedActions() async {
    await _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_failedKey);
    });
  }

  /// Removes one failed action (user chose "discard").
  static Future<void> discardFailedAction(String operationId) async {
    await _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      final existing = _decodeList(prefs.getString(_failedKey));
      existing.removeWhere((e) => e['operationId'] == operationId);
      await prefs.setString(_failedKey, jsonEncode(existing));
    });
  }

  /// Moves one failed action back into the live queue with a fresh attempt counter.
  static Future<void> retryFailedAction(String operationId) async {
    await _synchronized(() async {
      final prefs = await SharedPreferences.getInstance();
      final failed = _decodeList(prefs.getString(_failedKey));
      final idx = failed.indexWhere((e) => e['operationId'] == operationId);
      if (idx < 0) return;
      final item = {...failed.removeAt(idx), 'attempts': 0};
      item.remove('failureReason');
      final queue = _decodeList(prefs.getString(_syncQueueKey));
      queue.add(item);
      await prefs.setString(_failedKey, jsonEncode(failed));
      await prefs.setString(_syncQueueKey, jsonEncode(queue));
    });
  }

  static List<Map<String, dynamic>> _decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      // Corrupt preference (e.g. interrupted write): start clean rather than crash forever.
      return [];
    }
  }
}
