import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';

class AdminBranchesTab extends StatefulWidget {
  const AdminBranchesTab({super.key});

  @override
  State<AdminBranchesTab> createState() => _AdminBranchesTabState();
}

class _AdminBranchesTabState extends State<AdminBranchesTab> {
  List<BranchOption> _branches = [];
  ErpSubscriptionSummary? _subscription;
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
    try {
      final results = await Future.wait([
        ApiService.listErpBranches(),
        ApiService.getErpContext(),
      ]);
      _branches = results[0] as List<BranchOption>;
      final contextData = results[1] as ErpContext?;
      _subscription = contextData?.subscription;
      if (mounted) {
        context.read<AppBranchState>().onBranchesUpdated(_branches);
      }
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _loading = false);
  }

  bool get _canManage {
    final session = context.read<AuthState>().session;
    return session?.access.canManageBranches == true;
  }

  bool get _atBranchLimit => _subscription?.atBranchLimit == true;

  Future<void> _createBranch() async {
    if (_atBranchLimit) {
      final sub = _subscription!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Branch limit reached (${sub.activeBranches}/${sub.maxBranches} on ${sub.planName}). Upgrade in Billing.',
          ),
        ),
      );
      return;
    }

    final nameCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    final cityCtrl = TextEditingController(text: 'Addis Ababa');
    final chairsCtrl = TextEditingController(text: '4');
    final latCtrl = TextEditingController();
    final lngCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('New branch'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
              TextField(controller: areaCtrl, decoration: const InputDecoration(labelText: 'Area')),
              TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'City')),
              TextField(
                controller: chairsCtrl,
                decoration: const InputDecoration(labelText: 'Chairs'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: latCtrl,
                decoration: const InputDecoration(labelText: 'Latitude (optional)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              ),
              TextField(
                controller: lngCtrl,
                decoration: const InputDecoration(labelText: 'Longitude (optional)'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    final result = await ApiService.createErpBranch(
      name: nameCtrl.text.trim(),
      area: areaCtrl.text.trim(),
      locationCity: cityCtrl.text.trim(),
      chairsCount: int.tryParse(chairsCtrl.text.trim()) ?? 4,
      latitude: double.tryParse(latCtrl.text.trim()),
      longitude: double.tryParse(lngCtrl.text.trim()),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Branch created' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _editBranch(BranchOption branch) async {
    final nameCtrl = TextEditingController(text: branch.name);
    final areaCtrl = TextEditingController(text: branch.area);
    final cityCtrl = TextEditingController(text: branch.locationCity);
    final chairsCtrl = TextEditingController(text: '${branch.chairsCount}');
    final latCtrl = TextEditingController(
      text: branch.latitude != null ? '${branch.latitude}' : '',
    );
    final lngCtrl = TextEditingController(
      text: branch.longitude != null ? '${branch.longitude}' : '',
    );
    var active = branch.active;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: Text('Edit ${branch.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
                TextField(controller: areaCtrl, decoration: const InputDecoration(labelText: 'Area')),
                TextField(controller: cityCtrl, decoration: const InputDecoration(labelText: 'City')),
                TextField(
                  controller: chairsCtrl,
                  decoration: const InputDecoration(labelText: 'Chairs'),
                  keyboardType: TextInputType.number,
                ),
                TextField(
                  controller: latCtrl,
                  decoration: const InputDecoration(labelText: 'Latitude (optional)'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                ),
                TextField(
                  controller: lngCtrl,
                  decoration: const InputDecoration(labelText: 'Longitude (optional)'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                ),
                SwitchListTile(
                  title: const Text('Active'),
                  value: active,
                  onChanged: (v) => setDialogState(() => active = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;

    final result = await AdminApi.updateErpBranch(
      branchId: branch.id,
      name: nameCtrl.text.trim(),
      area: areaCtrl.text.trim(),
      locationCity: cityCtrl.text.trim(),
      chairsCount: int.tryParse(chairsCtrl.text.trim()) ?? branch.chairsCount,
      active: active,
      latitude: double.tryParse(latCtrl.text.trim()),
      longitude: double.tryParse(lngCtrl.text.trim()),
      clearCoordinates: latCtrl.text.trim().isEmpty && lngCtrl.text.trim().isEmpty,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Branch updated' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) {
      await _load();
      if (mounted) context.read<AppBranchState>().onBranchesUpdated(_branches);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = context.watch<AppBranchState>().selectedBranchId;
    final sub = _subscription;

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Text('Branches', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              if (_canManage)
                IconButton(
                  icon: Icon(Icons.add_business, color: _atBranchLimit ? Colors.grey : Colors.amber),
                  tooltip: _atBranchLimit ? 'Branch limit reached' : 'Add branch',
                  onPressed: _atBranchLimit ? null : _createBranch,
                ),
            ],
          ),
          if (sub != null) ...[
            const SizedBox(height: 4),
            Text(
              '${sub.planName}: ${sub.activeBranches}/${sub.maxBranches} branches'
              '${_atBranchLimit ? ' — limit reached, upgrade in Billing' : ''}',
              style: TextStyle(
                color: _atBranchLimit ? Colors.orange : Colors.grey,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_branches.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('No branches found', style: TextStyle(color: Colors.grey))),
            )
          else
            ..._branches.map(
              (b) => Card(
                color: b.id == selectedId ? Colors.indigo.shade900 : Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: b.active ? Colors.green.withValues(alpha: 0.2) : Colors.red.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          b.active ? 'Active' : 'Inactive',
                          style: TextStyle(
                            fontSize: 11,
                            color: b.active ? Colors.green : Colors.redAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    [
                      '${b.area} • ${b.locationCity} • ${b.chairsCount} chairs',
                      if (b.latitude != null && b.longitude != null)
                        '${b.latitude!.toStringAsFixed(4)}, ${b.longitude!.toStringAsFixed(4)}',
                    ].join('\n'),
                  ),
                  isThreeLine: b.latitude != null && b.longitude != null,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_canManage)
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.amber, size: 20),
                          onPressed: () => _editBranch(b),
                        ),
                      if (b.id == selectedId) const Icon(Icons.check_circle, color: Colors.amber),
                    ],
                  ),
                  onTap: b.active
                      ? () => context.read<AppBranchState>().selectBranch(b.id)
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
