import 'offline_cache_service.dart';
import 'api_service.dart';

/// Idempotent replay of queued barber / front-desk actions via /offline/operations/batch.
class OfflineSyncService {
  static const _maxAttempts = 5;

  static Future<int> replayPendingActions() async {
    final queue = await OfflineCacheService.readSyncQueue();
    if (queue.isEmpty) return 0;

    // Prepare standard batch requests for backend server
    final batchPayload = queue.map((item) {
      final operationId = item['operationId'] as String? ?? generateUuidV4();
      final deviceId = item['deviceId'] as String? ?? 'flutter-device-1';
      final userId = item['userId'] as String? ?? '00000000-0000-0000-0000-000000000000';
      final timestamp = item['timestamp'] as String? ?? DateTime.now().toUtc().toIso8601String();
      
      final rawType = item['operationType'] as String? ?? item['type'] as String? ?? 'UPDATE_STATUS';
      final operationType = rawType.toUpperCase().replaceAll('-', '_');

      Map<String, dynamic> payload;
      if (item.containsKey('payload') && item['payload'] is Map) {
        payload = Map<String, dynamic>.from(item['payload'] as Map);
      } else {
        payload = Map<String, dynamic>.from(item);
        payload.removeWhere((k, _) => ['operationId', 'deviceId', 'userId', 'timestamp', 'operationType', 'type', 'queuedAt', 'attempts'].contains(k));
      }

      return {
        'operationId': operationId,
        'deviceId': deviceId,
        'userId': userId,
        'timestamp': timestamp,
        'operationType': operationType,
        'payload': payload,
      };
    }).toList();

    final responses = await ApiService.submitOfflineBatch(batchPayload);
    if (responses == null) {
      // Network/server error during batch submit: preserve queue for next connectivity check
      return 0;
    }

    // Map responses by operationId
    final responseMap = <String, Map<String, dynamic>>{};
    for (final res in responses) {
      final opId = res['operationId'] as String?;
      if (opId != null) {
        responseMap[opId] = res;
      }
    }

    int synced = 0;
    final remaining = <Map<String, dynamic>>[];
    final poisoned = <Map<String, dynamic>>[];

    for (int i = 0; i < queue.length; i++) {
      final item = queue[i];
      final reqPayload = batchPayload[i];
      final opId = reqPayload['operationId'] as String;
      final res = responseMap[opId];
      final attempts = (item['attempts'] as num?)?.toInt() ?? 0;

      final isApplied = res != null && (res['status'] == 'APPLIED' || res['replayed'] == true);

      if (isApplied) {
        synced++;
      } else {
        final next = {...item, 'attempts': attempts + 1};
        if (attempts + 1 >= _maxAttempts) {
          poisoned.add(next);
        } else {
          remaining.add(next);
        }
      }
    }

    await OfflineCacheService.replaceSyncQueue(remaining);
    if (poisoned.isNotEmpty) {
      await OfflineCacheService.appendFailedActions(poisoned);
    }

    return synced;
  }
}
