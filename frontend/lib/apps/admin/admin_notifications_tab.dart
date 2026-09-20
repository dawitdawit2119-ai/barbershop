import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/widgets/empty_state.dart';
import '../../l10n/app_localizations.dart';

class AdminNotificationsTab extends StatefulWidget {
  const AdminNotificationsTab({super.key});

  @override
  State<AdminNotificationsTab> createState() => _AdminNotificationsTabState();
}

class _AdminNotificationsTabState extends State<AdminNotificationsTab> {
  List<NotificationLog> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final logs = await ApiService.getNotificationLogs();
    if (!mounted) return;
    setState(() {
      _logs = logs;
      _loading = false;
    });
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'DELIVERED':
        return Colors.greenAccent;
      case 'FAILED':
        return Colors.redAccent;
      default:
        return Colors.amber;
    }
  }

  Future<void> _composeMessage() async {
    final phoneCtrl = TextEditingController();
    final messageCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Send notification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone'), keyboardType: TextInputType.phone),
            TextField(controller: messageCtrl, decoration: const InputDecoration(labelText: 'Message'), maxLines: 3),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await ApiService.sendStaffNotification(
      phone: phoneCtrl.text.trim(),
      message: messageCtrl.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Notification queued' : (result.error ?? 'Send failed'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                onPressed: _composeMessage,
                icon: const Icon(Icons.send),
                label: const Text('Send message'),
              ),
            ),
          ),
          Expanded(
            child: _logs.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 40),
                      KEmptyState(
                        icon: Icons.notifications_none,
                        title: AppLocalizations.of(context)?.notifications ?? 'Notifications',
                        description: 'Staff messages and booking reminders will appear here.',
                        actionLabel: 'Send message',
                        onAction: _composeMessage,
                      ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _logs.length,
                    itemBuilder: (context, index) {
                      final log = _logs[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          leading: Icon(Icons.notifications, color: _statusColor(log.status)),
                          title: Text('${log.messageType} • ${log.channel}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(log.payload, maxLines: 2, overflow: TextOverflow.ellipsis),
                              if (log.sentAt != null)
                                Text(log.sentAt!, style: const TextStyle(color: Colors.grey, fontSize: 11)),
                            ],
                          ),
                          trailing: Text(log.status, style: TextStyle(color: _statusColor(log.status), fontWeight: FontWeight.bold, fontSize: 11)),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
