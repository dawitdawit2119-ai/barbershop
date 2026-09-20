import 'offline_cache_service.dart';
import 'api_service.dart';

/// Outcome of one replay pass, surfaced to the UI by [OfflineSyncCoordinator].
class OfflineSyncReport {
  final int synced;
  final int stillPending;
  final int newlyFailed;
  final bool transportFailed;

  const OfflineSyncReport({
    this.synced = 0,
    this.stillPending = 0,
    this.newlyFailed = 0,
    this.transportFailed = false,
  });

  bool get didAnything => synced > 0 || newlyFailed > 0;
}

/// Idempotent replay of queued barber / front-desk actions via /offline/operations/batch.
///
/// Rules:
/// * Batch is sent only once per pass; a transport failure leaves the queue untouched.
/// * Results are matched by `operationId`, never by array index.
/// * `APPLIED` (or a replayed APPLIED) removes the item.
/// * `FAILED` from the server is a definitive rejection (invalid transition, 403…) and moves the
///   item straight to the "needs attention" list — retrying it would fail the same way.
/// * Missing results (server did not answer for that id) retry up to [_maxAttempts] times.
class OfflineSyncService {
  static const _maxAttempts = 5;

  static Future<int> replayPendingActions() async => (await replay()).synced;

  static Future<OfflineSyncReport> replay() async {
    final queue = await OfflineCacheService.readSyncQueue();
    if (queue.isEmpty) return const OfflineSyncReport();

    final deviceId = await OfflineCacheService.deviceId();
    final batchPayload = queue.map((item) {
      final rawType = item['operationType'] as String? ?? item['type'] as String? ?? 'UPDATE_STATUS';
      Map<String, dynamic> payload;
      if (item.containsKey('payload') && item['payload'] is Map) {
        payload = Map<String, dynamic>.from(item['payload'] as Map);
      } else {
        payload = Map<String, dynamic>.from(item);
        payload.removeWhere((k, _) =>
            ['operationId', 'deviceId', 'userId', 'timestamp', 'operationType', 'type', 'queuedAt', 'attempts'].contains(k));
      }
      return {
        'operationId': item['operationId'] as String? ?? generateUuidV4(),
        'deviceId': item['deviceId'] as String? ?? deviceId,
        'userId': item['userId'] as String? ??
            OfflineCacheService.currentUserId ??
            '00000000-0000-0000-0000-000000000000',
        'timestamp': item['timestamp'] as String? ?? DateTime.now().toUtc().toIso8601String(),
        'operationType': rawType.toUpperCase().replaceAll('-', '_'),
        'payload': payload,
      };
    }).toList();

    final responses = await ApiService.submitOfflineBatch(batchPayload);
    if (responses == null) {
      // Still offline (or server unreachable): keep everything for the next attempt.
      return OfflineSyncReport(stillPending: queue.length, transportFailed: true);
    }

    final byId = <String, Map<String, dynamic>>{};
    for (final res in responses) {
      final opId = res['operationId']?.toString();
      if (opId != null) byId[opId] = res;
    }

    var synced = 0;
    final remaining = <Map<String, dynamic>>[];
    final failed = <Map<String, dynamic>>[];

    for (var i = 0; i < queue.length; i++) {
      final item = queue[i];
      final opId = batchPayload[i]['operationId'] as String;
      final res = byId[opId];
      final status = res?['status']?.toString().toUpperCase();
      final attempts = (item['attempts'] as num?)?.toInt() ?? 0;

      if (status == 'APPLIED') {
        synced++;
        continue;
      }
      if (status == 'FAILED') {
        failed.add({
          ...item,
          'operationId': opId,
          'attempts': attempts + 1,
          'failureReason': res?['message']?.toString() ?? res?['error']?.toString() ?? 'Rejected by server',
        });
        continue;
      }
      // No verdict for this id: transient. Retry a bounded number of times.
      final next = {...item, 'operationId': opId, 'attempts': attempts + 1};
      if (attempts + 1 >= _maxAttempts) {
        failed.add({...next, 'failureReason': 'No response after $_maxAttempts attempts'});
      } else {
        remaining.add(next);
      }
    }

    await OfflineCacheService.replaceSyncQueue(remaining);
    await OfflineCacheService.appendFailedActions(failed);

    return OfflineSyncReport(
      synced: synced,
      stillPending: remaining.length,
      newlyFailed: failed.length,
    );
  }
}
