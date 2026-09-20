import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/offline_sync_coordinator.dart';
import '../theme/kemekem_theme.dart';
import 'k_confirm_dialog.dart';

/// Compact status strip for screens that queue actions offline (barber workspace, front desk).
///
/// * Hidden when online with nothing pending.
/// * "Offline · 2 actions waiting" while disconnected.
/// * "Syncing…" during replay, "Sync now" button when online with a backlog.
/// * "1 action needs attention" opens [OfflineFailedActionsSheet] for retry / discard.
class OfflineSyncBanner extends StatelessWidget {
  const OfflineSyncBanner({super.key, this.margin = const EdgeInsets.fromLTRB(16, 8, 16, 0)});

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<OfflineSyncCoordinator>();
    final hasFailed = sync.failedCount > 0;
    final hasPending = sync.pendingCount > 0;
    if (sync.isOnline && !hasPending && !hasFailed && !sync.isSyncing) {
      return const SizedBox.shrink();
    }

    final Color tint;
    final IconData icon;
    final String text;
    if (hasFailed) {
      tint = KemekemColors.error;
      icon = Icons.error_outline;
      text = '${sync.failedCount} ${sync.failedCount == 1 ? 'action needs' : 'actions need'} attention';
    } else if (!sync.isOnline) {
      tint = KemekemColors.goldBright;
      icon = Icons.cloud_off_outlined;
      text = hasPending
          ? "You're offline · ${sync.pendingCount} ${sync.pendingCount == 1 ? 'action' : 'actions'} waiting to sync"
          : "You're offline · changes will sync when you reconnect";
    } else if (sync.isSyncing) {
      tint = KemekemColors.gold;
      icon = Icons.sync;
      text = 'Syncing ${sync.pendingCount} ${sync.pendingCount == 1 ? 'action' : 'actions'}…';
    } else {
      tint = KemekemColors.gold;
      icon = Icons.cloud_upload_outlined;
      text = '${sync.pendingCount} ${sync.pendingCount == 1 ? 'action' : 'actions'} waiting to sync';
    }

    return Semantics(
      liveRegion: true,
      label: text,
      child: Container(
        margin: margin,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: tint.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            if (sync.isSyncing)
              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: tint))
            else
              Icon(icon, size: 18, color: tint),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 13), maxLines: 2),
            ),
            if (hasFailed)
              TextButton(
                onPressed: () => OfflineFailedActionsSheet.show(context),
                style: TextButton.styleFrom(minimumSize: const Size(64, 40), foregroundColor: tint),
                child: const Text('Review'),
              )
            else if (sync.isOnline && hasPending && !sync.isSyncing)
              TextButton(
                onPressed: () => sync.syncNow(),
                style: TextButton.styleFrom(minimumSize: const Size(64, 40), foregroundColor: tint),
                child: const Text('Sync now'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lists actions the server rejected during replay so the barber can retry or discard them
/// instead of losing them silently.
class OfflineFailedActionsSheet extends StatefulWidget {
  const OfflineFailedActionsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const OfflineFailedActionsSheet(),
    );
  }

  @override
  State<OfflineFailedActionsSheet> createState() => _OfflineFailedActionsSheetState();
}

class _OfflineFailedActionsSheetState extends State<OfflineFailedActionsSheet> {
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await context.read<OfflineSyncCoordinator>().failedActions();
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  String _describe(Map<String, dynamic> item) {
    final type = (item['operationType'] ?? '').toString();
    final payload = item['payload'];
    final status = payload is Map ? payload['status']?.toString() : null;
    switch (type) {
      case 'COMPLETE_SERVICE':
        return 'Checkout & complete';
      case 'UPDATE_STATUS':
        return 'Mark ${(status ?? 'status').replaceAll('_', ' ').toLowerCase()}';
      default:
        return type.replaceAll('_', ' ').toLowerCase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.read<OfflineSyncCoordinator>();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Needs attention',
                style: TextStyle(color: KemekemColors.goldBright, fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
              'These actions were saved while offline but the server could not apply them. '
              'Retry if it was a temporary problem, or discard if the appointment has since changed.',
              style: TextStyle(color: Colors.white60, fontSize: 13, height: 1.35),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
            else if (_items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text('Nothing needs attention.', style: TextStyle(color: Colors.white60))),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.5),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const Divider(color: Colors.white12, height: 1),
                  itemBuilder: (context, i) {
                    final item = _items[i];
                    final opId = item['operationId']?.toString() ?? '';
                    final reason = item['failureReason']?.toString();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_describe(item), style: const TextStyle(color: Colors.white)),
                      subtitle: reason == null
                          ? null
                          : Text(reason, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Retry',
                            icon: Icon(Icons.refresh, color: KemekemColors.goldBright),
                            onPressed: () async {
                              await sync.retryFailed(opId);
                              _load();
                            },
                          ),
                          IconButton(
                            tooltip: 'Discard',
                            icon: Icon(Icons.delete_outline, color: KemekemColors.error),
                            onPressed: () async {
                              final ok = await showKConfirmDialog(
                                context,
                                title: 'Discard this action?',
                                message: 'It will not be sent to the server. This cannot be undone.',
                                confirmLabel: 'Discard',
                                destructive: true,
                                icon: Icons.delete_outline,
                              );
                              if (!ok) return;
                              await sync.discardFailed(opId);
                              _load();
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
