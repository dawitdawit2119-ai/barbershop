import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';

class AdminAuditTab extends StatefulWidget {
  const AdminAuditTab({super.key});

  @override
  State<AdminAuditTab> createState() => _AdminAuditTabState();
}

class _AdminAuditTabState extends State<AdminAuditTab> {
  List<AuditLogEntry> _logs = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    _logs = await ApiService.getAuditLogs();

    if (mounted) {
      setState(() {
        _loading = false;
        if (_logs.isEmpty && _error == null) {
          // keep empty state
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    if (_error != null) {
      return Center(child: Text(_error!, style: const TextStyle(color: Colors.grey)));
    }

    if (_logs.isEmpty) {
      return const Center(child: Text('No audit entries yet'));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _logs.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, index) {
          final log = _logs[index];
          return Card(
            color: Colors.grey.shade900,
            child: ListTile(
              title: Text(log.action, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.amber)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${log.entityName}${log.entityId != null ? ' • ${log.entityId}' : ''}'),
                  if (log.userEmail.isNotEmpty) Text('By ${log.userEmail}', style: const TextStyle(fontSize: 12)),
                  if (log.createdAt != null)
                    Text(
                      DateFormat('MMM d, HH:mm').format(log.createdAt!.toLocal()),
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                ],
              ),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }
}
