import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';

/// Message log for the signed-in customer (SMS / push copies).
Future<void> showNotificationsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: KemekemColors.surfaceElevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      minChildSize: 0.35,
      builder: (_, controller) => _NotificationsSheet(scrollController: controller),
    ),
  );
}

class _NotificationsSheet extends StatefulWidget {
  final ScrollController scrollController;

  const _NotificationsSheet({required this.scrollController});

  @override
  State<_NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends State<_NotificationsSheet> {
  List<NotificationLog>? _logs;

  @override
  void initState() {
    super.initState();
    ApiService.getMyNotifications().then((logs) {
      if (mounted) setState(() => _logs = logs);
    });
  }

  @override
  Widget build(BuildContext context) {
    final logs = _logs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: KemekemColors.border, borderRadius: BorderRadius.circular(2))),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text('Notifications', style: kemekemDisplay(context, size: 22)),
        ),
        Expanded(
          child: logs == null
              ? ListView(
                  controller: widget.scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: const [KSkeletonList(count: 3, leadingCircle: false)],
                )
              : logs.isEmpty
                  ? const KEmptyState(
                      icon: Icons.notifications_none_rounded,
                      title: 'No messages yet',
                      description: 'Booking confirmations and queue updates will show up here.',
                    )
                  : ListView.separated(
                      controller: widget.scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: logs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, i) {
                        final log = logs[i];
                        return KFadeSlideIn(
                          index: i,
                          child: KBentoTile(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(log.messageType,
                                    style: TextStyle(fontWeight: FontWeight.w700, color: KemekemColors.goldBright)),
                                Text(log.recipientPhone,
                                    style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                                const SizedBox(height: 8),
                                Text(log.payload,
                                    style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}
