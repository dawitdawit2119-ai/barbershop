import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/kemekem_theme.dart';
import '../../../core/widgets/k_layouts.dart';

class CustomerQueueBanner extends StatelessWidget {
  final QueueItem queueItem;
  final LiveShopStatus? liveShop;
  final VoidCallback? onCancel;

  const CustomerQueueBanner({
    super.key,
    required this.queueItem,
    this.liveShop,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final ahead = liveShop?.queue
            .where((i) => i.queueNumber < queueItem.queueNumber && i.status != 'COMPLETED' && i.status != 'CANCELLED')
            .length ??
        0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: KBentoTile(
        gradient: const LinearGradient(colors: [Color(0xFF2A1F0A), Color(0xFF140F05)]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: KemekemColors.goldBright,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Ticket #${queueItem.queueNumber}',
                    style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ),
                const Spacer(),
                if (onCancel != null && queueItem.status != 'IN_CHAIR' && queueItem.status != 'COMPLETED')
                  TextButton.icon(
                    onPressed: onCancel,
                    icon: const Icon(Icons.cancel_outlined, size: 16, color: Colors.redAccent),
                    label: const Text('Cancel', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Status: ${queueItem.status}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(
                        ahead == 0 ? 'You are next in line!' : '$ahead client(s) ahead of you',
                        style: const TextStyle(color: KemekemColors.textMuted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: KemekemColors.gold.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('~${queueItem.estimatedWaitMinutes}', style: const TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 16)),
                        const Text('min', style: TextStyle(color: KemekemColors.textMuted, fontSize: 10)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
