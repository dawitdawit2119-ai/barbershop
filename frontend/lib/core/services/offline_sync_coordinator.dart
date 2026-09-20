import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import 'offline_cache_service.dart';
import 'offline_sync_service.dart';

/// App-wide owner of the offline queue lifecycle.
///
/// * Listens to connectivity and replays the queue as soon as the device is back online.
/// * Exposes `pendingCount` / `failedCount` / `isOnline` for status chips and the
///   "needs attention" inbox, so every screen shows the same truth.
/// * Debounces replays so a burst of connectivity events triggers one batch.
class OfflineSyncCoordinator extends ChangeNotifier {
  OfflineSyncCoordinator({Connectivity? connectivity}) : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _debounce;
  bool _syncing = false;
  bool _online = true;
  int _pendingCount = 0;
  int _failedCount = 0;
  OfflineSyncReport? _lastReport;
  DateTime? _lastSyncedAt;

  bool get isOnline => _online;
  bool get isSyncing => _syncing;
  int get pendingCount => _pendingCount;
  int get failedCount => _failedCount;
  OfflineSyncReport? get lastReport => _lastReport;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get hasWork => _pendingCount > 0 || _failedCount > 0;

  Future<void> start() async {
    await refreshCounts();
    try {
      final initial = await _connectivity.checkConnectivity();
      _online = _isConnected(initial);
    } catch (_) {
      _online = true; // Assume online if the plugin is unavailable (e.g. tests / desktop).
    }
    _sub?.cancel();
    _sub = _connectivity.onConnectivityChanged.listen((results) {
      final nowOnline = _isConnected(results);
      final cameBackOnline = nowOnline && !_online;
      _online = nowOnline;
      notifyListeners();
      if (cameBackOnline) _scheduleSync();
    });
    if (_online && _pendingCount > 0) _scheduleSync();
  }

  static bool _isConnected(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  void _scheduleSync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () => syncNow());
  }

  /// Replays the queue once. Safe to call repeatedly; concurrent calls are coalesced.
  Future<OfflineSyncReport> syncNow() async {
    if (_syncing) return _lastReport ?? const OfflineSyncReport();
    _syncing = true;
    notifyListeners();
    try {
      final report = await OfflineSyncService.replay();
      _lastReport = report;
      if (!report.transportFailed) _lastSyncedAt = DateTime.now();
      if (report.transportFailed) _online = false;
      await refreshCounts(notify: false);
      return report;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  /// Called after any enqueue so chips update immediately.
  Future<void> refreshCounts({bool notify = true}) async {
    _pendingCount = (await OfflineCacheService.readSyncQueue()).length;
    _failedCount = (await OfflineCacheService.readFailedActions()).length;
    if (notify) notifyListeners();
  }

  Future<List<Map<String, dynamic>>> failedActions() => OfflineCacheService.readFailedActions();

  Future<void> retryFailed(String operationId) async {
    await OfflineCacheService.retryFailedAction(operationId);
    await refreshCounts();
    if (_online) _scheduleSync();
  }

  Future<void> discardFailed(String operationId) async {
    await OfflineCacheService.discardFailedAction(operationId);
    await refreshCounts();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _debounce?.cancel();
    super.dispose();
  }
}
