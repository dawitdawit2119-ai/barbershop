import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';

class AdminChairsTab extends StatefulWidget {
  const AdminChairsTab({super.key});

  @override
  State<AdminChairsTab> createState() => _AdminChairsTabState();
}

class _AdminChairsTabState extends State<AdminChairsTab> {
  BranchUtilization? _util;
  List<ShiftTemplate> _templates = [];
  List<AdminBarberDto> _barbers = [];
  String? _selectedBarberId;
  String? _loadedBranchId;
  bool _loading = true;
  String? _error;

  bool get _canManage {
    final session = context.read<AuthState>().session;
    return session?.access.canManageChairs == true;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.watch<AppBranchState>().selectedBranchId;
    if (_loadedBranchId == branchId) return;
    _loadedBranchId = branchId;
    _load();
  }

  Future<void> _load() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    if (branchId.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'Select a branch first';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        AdminApi.getBranchUtilization(branchId),
        AdminApi.listShiftTemplates(branchId),
        ApiService.listAdminBarbers(branchId),
      ]);
      if (!mounted) return;
      final util = results[0] as BranchUtilization?;
      final templates = results[1] as List<ShiftTemplate>;
      final barbers = results[2] as List<AdminBarberDto>;
      setState(() {
        _util = util;
        _templates = templates;
        _barbers = barbers;
        _selectedBarberId ??= barbers.isNotEmpty ? barbers.first.id : null;
        _loading = false;
        if (util == null) _error = 'Could not load chair utilization';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Failed to load chairs';
      });
    }
  }

  Future<void> _assign(ChairDto chair) async {
    final barberId = _selectedBarberId;
    if (barberId == null) return;
    final result = await AdminApi.assignChair(chair.id, barberId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Chair assigned' : (result.error ?? 'Assign failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _unassign(ChairDto chair) async {
    final result = await AdminApi.unassignChair(chair.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Chair freed' : (result.error ?? 'Unassign failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _applyTemplate(ShiftTemplate template) async {
    final barberId = _selectedBarberId;
    if (barberId == null) return;
    final result = await AdminApi.applyShiftTemplate(template.id, barberId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Shift applied to barber schedule' : (result.error ?? 'Apply failed'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }
    if (_error != null && _util == null) {
      return Center(child: Text(_error!, style: const TextStyle(color: Colors.grey)));
    }

    final util = _util!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Utilization ${util.utilizationPercent.toStringAsFixed(0)}% · ${util.occupiedChairs}/${util.totalChairs} occupied',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber),
          ),
          const SizedBox(height: 12),
          if (_barbers.isNotEmpty) ...[
            DropdownButtonFormField<String>(
              initialValue: _selectedBarberId,
              decoration: const InputDecoration(labelText: 'Barber for assign / shifts'),
              items: _barbers
                  .map((b) => DropdownMenuItem(value: b.id, child: Text(b.fullName)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedBarberId = v),
            ),
            const SizedBox(height: 16),
          ],
          ...util.chairs.map(
            (chair) => Card(
              color: Colors.grey.shade900,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(chair.label),
                subtitle: Text(
                  [
                    chair.status,
                    if (chair.assignedBarberName != null) chair.assignedBarberName!,
                    if (chair.currentCustomerName != null) 'Cutting: ${chair.currentCustomerName}',
                  ].join(' · '),
                ),
                trailing: _canManage
                    ? Wrap(
                        spacing: 4,
                        children: [
                          if (chair.assignedBarberId == null)
                            TextButton(onPressed: () => _assign(chair), child: const Text('Assign'))
                          else
                            TextButton(onPressed: () => _unassign(chair), child: const Text('Free')),
                        ],
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Shift templates', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
          const SizedBox(height: 8),
          if (_templates.isEmpty)
            const Text('No templates for this branch', style: TextStyle(color: Colors.grey))
          else
            ..._templates.map(
              (t) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(t.name),
                  subtitle: Text('${t.startTime} – ${t.endTime}'),
                  trailing: _canManage
                      ? TextButton(onPressed: () => _applyTemplate(t), child: const Text('Apply'))
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
