import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/auth_state.dart';

class AdminMarketingTab extends StatefulWidget {
  const AdminMarketingTab({super.key});

  @override
  State<AdminMarketingTab> createState() => _AdminMarketingTabState();
}

class _AdminMarketingTabState extends State<AdminMarketingTab> {
  List<MarketingRuleDto> _rules = [];
  bool _loading = true;

  static const _segments = ['INACTIVE', 'AT_RISK', 'VIP', 'REGULAR', 'NEW', 'ALL'];
  static const _channels = ['SMS', 'EMAIL', 'PUSH', 'WHATSAPP'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _canManage =>
      context.read<AuthState>().session?.access.canManageMarketing ?? false;

  Future<void> _load() async {
    setState(() => _loading = true);
    final rules = await AdminApi.listMarketingRules();
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _loading = false;
    });
  }

  Future<void> _delete(MarketingRuleDto rule) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${rule.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await AdminApi.deleteMarketingRule(rule.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Rule deleted' : (result.error ?? 'Delete failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _showEditor({MarketingRuleDto? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final messageCtrl = TextEditingController(
      text: existing?.messageTemplate ??
          "Hi {name}! It's been a while — book your next cut before slots fill up.",
    );
    final daysCtrl = TextEditingController(text: '${existing?.daysThreshold ?? 21}');
    var segment = existing?.targetSegment ?? 'INACTIVE';
    var channel = existing?.channel ?? 'SMS';
    var active = existing?.active ?? true;
    String? dialogError;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: Text(existing == null ? 'New marketing rule' : 'Edit rule'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dialogError != null) ...[
                  Text(dialogError!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  const SizedBox(height: 8),
                ],
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
                DropdownButtonFormField<String>(
                  key: ValueKey('seg-$segment'),
                  initialValue: segment,
                  decoration: const InputDecoration(labelText: 'Target segment'),
                  items: _segments.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                  onChanged: (v) => setDialog(() => segment = v ?? segment),
                ),
                DropdownButtonFormField<String>(
                  key: ValueKey('ch-$channel'),
                  initialValue: channel,
                  decoration: const InputDecoration(labelText: 'Channel'),
                  items: _channels.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (v) => setDialog(() => channel = v ?? channel),
                ),
                TextField(
                  controller: daysCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Days since last visit'),
                ),
                TextField(
                  controller: messageCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Message (use {name})'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  value: active,
                  onChanged: (v) => setDialog(() => active = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty || messageCtrl.text.trim().isEmpty) {
                  setDialog(() => dialogError = 'Name and message are required');
                  return;
                }
                final body = {
                  'name': nameCtrl.text.trim(),
                  'ruleType': existing?.ruleType ?? 'REBOOKING_REMINDER',
                  'targetSegment': segment,
                  'channel': channel,
                  'messageTemplate': messageCtrl.text.trim(),
                  'daysThreshold': int.tryParse(daysCtrl.text.trim()) ?? 21,
                  'active': active,
                };
                final result = existing == null
                    ? await AdminApi.createMarketingRule(body)
                    : await AdminApi.updateMarketingRule(existing.id, body);
                if (!ctx.mounted) return;
                if (!result.isSuccess) {
                  setDialog(() => dialogError = result.error ?? 'Save failed');
                  return;
                }
                Navigator.pop(ctx);
                if (mounted) {
                  _load();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(existing == null ? 'Rule created' : 'Rule updated')),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Text('Marketing rules', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              if (_canManage)
                IconButton(
                  icon: const Icon(Icons.add, color: Colors.amber),
                  tooltip: 'Add rule',
                  onPressed: () => _showEditor(),
                ),
            ],
          ),
          if (_rules.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No marketing rules yet', style: TextStyle(color: Colors.grey))),
            )
          else
            ..._rules.map(
              (rule) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(rule.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${rule.targetSegment} · ${rule.channel} · ${rule.daysThreshold}d\n${rule.messageTemplate}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        rule.active ? Icons.check_circle : Icons.cancel,
                        color: rule.active ? Colors.green : Colors.grey,
                        size: 18,
                      ),
                      if (_canManage) ...[
                        IconButton(
                          icon: const Icon(Icons.edit, size: 18),
                          onPressed: () => _showEditor(existing: rule),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                          onPressed: () => _delete(rule),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
