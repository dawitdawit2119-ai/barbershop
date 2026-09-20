import 'dart:convert';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import '../config/api_config.dart';
import '../models/models.dart';
import 'api_service.dart';
import 'token_storage.dart';

/// Live queue channel. Snapshots are authoritative from Postgres; Redis is only a cache.
/// On reconnect, REST snapshot is fetched so duplicate/stale WS frames cannot leave UI wrong.
class QueueWebSocketService {
  static String get wsUrl => ApiConfig.wsUrl;

  StompClient? _client;
  void Function(List<QueueItem>)? onQueueUpdate;
  void Function(bool connected)? onConnectionChanged;

  bool _connected = false;
  bool get isConnected => _connected;

  String? _branchId;
  int _lastSequence = 0;

  Future<void> connect(String branchId) async {
    disconnect();
    _branchId = branchId;
    _lastSequence = 0;

    final token = await TokenStorage.readToken();
    final connectHeaders = <String, String>{};
    if (token != null && token.isNotEmpty) {
      connectHeaders['Authorization'] = 'Bearer $token';
    }

    _client = StompClient(
      config: StompConfig(
        url: wsUrl,
        stompConnectHeaders: connectHeaders,
        onConnect: (frame) async {
          _setConnected(true);
          _client!.subscribe(
            destination: '/topic/shop/$branchId/queue',
            callback: (frame) {
              if (frame.body == null) return;
              _applyPayload(frame.body!);
            },
          );
          // Resync from Postgres-backed snapshot after every (re)connect.
          await resyncFromServer();
        },
        onDisconnect: (_) => _setConnected(false),
        onWebSocketError: (_) => _setConnected(false),
        onStompError: (_) => _setConnected(false),
        reconnectDelay: const Duration(seconds: 5),
      ),
    );
    _client!.activate();
  }

  /// Force REST snapshot (Postgres authoritative, Redis warm if available).
  Future<void> resyncFromServer() async {
    final branchId = _branchId;
    if (branchId == null) return;
    try {
      final snapshot = await ApiService.fetchQueueSnapshot(branchId);
      if (snapshot == null) return;
      _acceptSnapshot(snapshot);
    } catch (_) {
      // Soft-fail — next WS frame or poll will recover.
    }
  }

  void _applyPayload(String body) {
    final decoded = jsonDecode(body);
    if (decoded is List) {
      // Legacy list payload (pre-snapshot envelope).
      onQueueUpdate?.call(
        decoded.map((q) => QueueItem.fromJson(q as Map<String, dynamic>)).toList(),
      );
      return;
    }
    if (decoded is Map<String, dynamic>) {
      _acceptSnapshot(QueueSnapshot.fromJson(decoded));
    }
  }

  void _acceptSnapshot(QueueSnapshot snapshot) {
    // Ignore duplicate / out-of-order frames (replay after reconnect).
    if (snapshot.sequence > 0 && snapshot.sequence < _lastSequence) {
      return;
    }
    if (snapshot.sequence == _lastSequence && _lastSequence > 0) {
      return;
    }
    if (snapshot.sequence > 0) {
      _lastSequence = snapshot.sequence;
    }
    onQueueUpdate?.call(snapshot.items);
  }

  void _setConnected(bool value) {
    if (_connected == value) return;
    _connected = value;
    onConnectionChanged?.call(value);
  }

  void disconnect() {
    _client?.deactivate();
    _client = null;
    _branchId = null;
    _lastSequence = 0;
    _setConnected(false);
  }
}
