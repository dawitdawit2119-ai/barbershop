import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/auth_state.dart';

class AdminPricingTab extends StatefulWidget {
  const AdminPricingTab({super.key});

  @override
  State<AdminPricingTab> createState() => _AdminPricingTabState();
}

class _AdminPricingTabState extends State<AdminPricingTab> {
  List<PricingRuleDto> _rules = [];
  bool _loading = true;

  static const _ruleTypes = ['WEEKEND_PEAK', 'VIP_BARBER', 'OFF_PEAK', 'PEAK_HOUR', 'PROMO'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _canManage =>
      context.read<AuthState>().session?.access.canManagePricing ?? false;

  Future<void> _load() async {
    setState(() => _loading = true);
    final rules = await AdminApi.listPricingRules();
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _loading = false;
    });
  }

  Future<void> _delete(PricingRuleDto rule) async {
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
    final result = await AdminApi.deletePricingRule(rule.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Rule deleted' : (result.error ?? 'Delete failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _showEditor({PricingRuleDto? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final amountCtrl = TextEditingController(text: existing?.amountEtb.toStringAsFixed(0) ?? '50');
    final ratingCtrl = TextEditingController(text: '${existing?.minBarberRating ?? 4.9}');
    final hourStartCtrl = TextEditingController(text: '${existing?.hourStart ?? 8}');
    final hourEndCtrl = TextEditingController(text: '${existing?.hourEnd ?? 11}');
    final priorityCtrl = TextEditingController(text: '${existing?.priority ?? 10}');
    var ruleType = existing?.ruleType ?? 'PROMO';
    var amountType = existing?.amountType ?? 'FIXED';
    var appliesWeekend = existing?.appliesWeekend ?? false;
    var active = existing?.active ?? true;
    String? dialogError;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: Text(existing == null ? 'New pricing rule' : 'Edit rule'),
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
                  key: ValueKey('type-$ruleType'),
                  initialValue: ruleType,
                  decoration: const InputDecoration(labelText: 'Rule type'),
                  items: _ruleTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (v) => setDialog(() => ruleType = v ?? ruleType),
                ),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount'),
                ),
                DropdownButtonFormField<String>(
                  key: ValueKey('amt-$amountType'),
                  initialValue: amountType,
                  decoration: const InputDecoration(labelText: 'Amount type'),
                  items: const [
                    DropdownMenuItem(value: 'FIXED', child: Text('FIXED (ETB)')),
                    DropdownMenuItem(value: 'PERCENT', child: Text('PERCENT')),
                  ],
                  onChanged: (v) => setDialog(() => amountType = v ?? amountType),
                ),
                if (ruleType == 'VIP_BARBER')
                  TextField(
                    controller: ratingCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Min barber rating'),
                  ),
                if (ruleType == 'OFF_PEAK' || ruleType == 'PEAK_HOUR') ...[
                  TextField(
                    controller: hourStartCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Hour start'),
                  ),
                  TextField(
                    controller: hourEndCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Hour end'),
                  ),
                ],
                TextField(
                  controller: priorityCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Priority'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Applies weekend'),
                  value: appliesWeekend,
                  onChanged: (v) => setDialog(() => appliesWeekend = v),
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
                if (nameCtrl.text.trim().isEmpty) {
                  setDialog(() => dialogError = 'Name is required');
                  return;
                }
                final body = <String, dynamic>{
                  'name': nameCtrl.text.trim(),
                  'ruleType': ruleType,
                  'amountEtb': double.tryParse(amountCtrl.text.trim()) ?? 0,
                  'amountType': amountType,
                  'appliesWeekend': appliesWeekend,
                  'active': active,
                  'priority': int.tryParse(priorityCtrl.text.trim()) ?? 10,
                };
                if (ruleType == 'VIP_BARBER') {
                  body['minBarberRating'] = double.tryParse(ratingCtrl.text.trim()) ?? 4.9;
                }
                if (ruleType == 'OFF_PEAK' || ruleType == 'PEAK_HOUR') {
                  body['hourStart'] = int.tryParse(hourStartCtrl.text.trim()) ?? 8;
                  body['hourEnd'] = int.tryParse(hourEndCtrl.text.trim()) ?? 11;
                }
                final result = existing == null
                    ? await AdminApi.createPricingRule(body)
                    : await AdminApi.updatePricingRule(existing.id, body);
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
              const Text('Pricing rules', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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
              child: Center(child: Text('No pricing rules configured', style: TextStyle(color: Colors.grey))),
            )
          else
            ..._rules.map(
              (rule) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(rule.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${rule.ruleType} · ${rule.amountLabel} · priority ${rule.priority}'),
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
