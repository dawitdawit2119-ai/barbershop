import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/offline_cache_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';

class BarberQueuePanel extends StatelessWidget {
  final List<QueueItem> queue;
  final ValueChanged<QueueItem>? onAdvance;

  const BarberQueuePanel({super.key, required this.queue, this.onAdvance});

  Future<void> _updateStatus(BuildContext context, QueueItem item, String status) async {
    final result = await ApiService.updateQueueStatus(item.id, status);
    if (!context.mounted) return;
    if (result.isSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(status == 'IN_CHAIR' ? 'Guest seated' : status == 'COMPLETED' ? 'Walk-in done' : 'Queue updated')),
      );
      onAdvance?.call(item);
      return;
    }
    await OfflineCacheService.enqueueSync({
      'type': 'update_queue',
      'queueId': item.id,
      'status': status,
    });
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Offline — queue update queued')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final active = queue
        .where((q) => q.status == 'WAITING' || q.status == 'NOTIFIED' || q.status == 'IN_CHAIR')
        .toList();
    if (active.isEmpty) {
      return const KEmptyState(
        icon: Icons.people_outline,
        title: 'No walk-ins waiting',
        description: 'New queue tickets will show here for notify, seat, and finish.',
      );
    }

    return Column(
      children: active.map((item) {
        final inChair = item.status == 'IN_CHAIR';
        return Card(
          color: KemekemColors.surfaceElevated,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(item.customerName),
            subtitle: Text('#${item.queueNumber} · ${item.status} · ~${item.estimatedWaitMinutes} min'),
            trailing: Wrap(
              spacing: 0,
              children: [
                if (!inChair) ...[
                  TextButton(onPressed: () => _updateStatus(context, item, 'NOTIFIED'), child: const Text('Notify')),
                  TextButton(onPressed: () => _updateStatus(context, item, 'IN_CHAIR'), child: const Text('Seat')),
                ] else ...[
                  TextButton(onPressed: () => _updateStatus(context, item, 'COMPLETED'), child: const Text('Done')),
                  TextButton(
                    onPressed: () => _updateStatus(context, item, 'SKIPPED'),
                    child: const Text('Skip', style: TextStyle(color: Colors.orangeAccent)),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
