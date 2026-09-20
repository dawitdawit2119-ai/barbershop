import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/rbac/rbac.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';

class AdminManagementTab extends StatefulWidget {
  const AdminManagementTab({super.key});

  @override
  State<AdminManagementTab> createState() => _AdminManagementTabState();
}

class _AdminManagementTabState extends State<AdminManagementTab> with SingleTickerProviderStateMixin {
  late TabController _innerTabController;

  List<BranchOption> _branches = [];
  String _branchId = '';
  List<AdminServiceDto> _services = [];
  List<AdminBarberDto> _barbers = [];
  AdminBarberDto? _selectedBarber;
  List<ScheduleDto> _schedules = [];
  ErpSubscriptionSummary? _subscription;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _innerTabController = TabController(length: 3, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.watch<AppBranchState>().selectedBranchId;
    if (_branchId != branchId || _branches.isEmpty) {
      _branchId = branchId;
      _loadAll();
    }
  }

  @override
  void dispose() {
    _innerTabController.dispose();
    super.dispose();
  }

  AccessPolicy? get _access => context.read<AuthState>().session?.access;

  bool get _canManageServices => _access?.can(PermissionCodes.servicesManage) == true;
  bool get _canManageBarbers => _access?.can(PermissionCodes.barbersManage) == true;
  bool get _atBarberLimit => _subscription?.atBarberLimit == true;

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.listErpBranches(),
      ApiService.listAdminServices(_branchId),
      ApiService.listAdminBarbers(_branchId),
      ApiService.getErpContext(),
    ]);
    if (!mounted) return;
    final branches = (results[0] as List<BranchOption>).where((b) => b.active).toList();
    final erp = results[3] as ErpContext?;
    var branchId = _branchId;
    if (branches.isNotEmpty && !branches.any((b) => b.id == branchId)) {
      branchId = branches.first.id;
      context.read<AppBranchState>().selectBranch(branchId);
    }
    setState(() {
      _branches = branches;
      _branchId = branchId;
      _services = results[1] as List<AdminServiceDto>;
      _barbers = results[2] as List<AdminBarberDto>;
      _subscription = erp?.subscription;
      _loading = false;
    });
  }

  Future<void> _loadSchedules(AdminBarberDto barber) async {
    setState(() {
      _selectedBarber = barber;
      _loading = true;
    });
    final schedules = await ApiService.getBarberSchedules(barber.id);
    if (!mounted) return;
    // Ensure all 7 days exist for editing.
    final byDay = {for (final s in schedules) s.dayOfWeek: s};
    final merged = <ScheduleDto>[];
    for (var day = 1; day <= 7; day++) {
      merged.add(
        byDay[day] ??
            ScheduleDto(
              id: '',
              dayOfWeek: day,
              dayLabel: ScheduleDto.weekdayName(day),
              startTime: '08:00',
              endTime: '20:00',
              active: day <= 6,
            ),
      );
    }
    setState(() {
      _schedules = merged;
      _loading = false;
      _innerTabController.index = 2;
    });
  }

  Future<void> _showServiceDialog({AdminServiceDto? existing}) async {
    if (!_canManageServices) return;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final durationCtrl = TextEditingController(text: '${existing?.durationMinutes ?? 25}');
    final priceCtrl = TextEditingController(text: '${existing?.priceEtb.toInt() ?? 500}');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text(existing == null ? 'Add Service' : 'Edit Service'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
            TextField(controller: durationCtrl, decoration: const InputDecoration(labelText: 'Duration (min)'), keyboardType: TextInputType.number),
            TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Price ETB'), keyboardType: TextInputType.number),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    final duration = int.tryParse(durationCtrl.text) ?? 25;
    final price = double.tryParse(priceCtrl.text) ?? 500;

    final created = existing == null
        ? await ApiService.createService(
            branchId: _branchId,
            name: nameCtrl.text,
            description: descCtrl.text,
            durationMinutes: duration,
            priceEtb: price,
          )
        : await ApiService.updateService(
            serviceId: existing.id,
            name: nameCtrl.text,
            description: descCtrl.text,
            durationMinutes: duration,
            priceEtb: price,
          );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(created != null ? 'Service saved' : 'Could not save service')),
    );
    _loadAll();
  }

  Future<void> _showBarberDialog({AdminBarberDto? existing}) async {
    if (!_canManageBarbers) return;
    if (existing == null && _atBarberLimit) {
      final sub = _subscription!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Barber limit reached (${sub.activeBarbers}/${sub.maxBarbers} on ${sub.planName}). Upgrade in Billing.',
          ),
        ),
      );
      return;
    }

    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '+2519');
    var compensation = existing?.compensationType ?? 'COMMISSION';
    var available = existing?.available ?? true;
    final commissionCtrl = TextEditingController(text: '${existing?.commissionRate.toInt() ?? 40}');
    final salaryCtrl = TextEditingController(text: '${existing?.monthlySalary.toInt() ?? 0}');
    final rentCtrl = TextEditingController(text: '${existing?.chairRentWeekly.toInt() ?? 0}');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModal) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: Text(existing == null ? 'Add Barber' : 'Edit Barber'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full Name')),
                TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
                DropdownButtonFormField<String>(
                  key: ValueKey(compensation),
                  initialValue: compensation,
                  items: const [
                    DropdownMenuItem(value: 'COMMISSION', child: Text('Commission')),
                    DropdownMenuItem(value: 'FIXED_SALARY', child: Text('Fixed Salary')),
                    DropdownMenuItem(value: 'CHAIR_RENTAL', child: Text('Chair Rental')),
                  ],
                  onChanged: (v) => setModal(() => compensation = v ?? 'COMMISSION'),
                  decoration: const InputDecoration(labelText: 'Compensation'),
                ),
                if (compensation == 'COMMISSION' || compensation == 'HYBRID')
                  TextField(
                    controller: commissionCtrl,
                    decoration: const InputDecoration(labelText: 'Commission %'),
                    keyboardType: TextInputType.number,
                  ),
                if (compensation == 'FIXED_SALARY')
                  TextField(
                    controller: salaryCtrl,
                    decoration: const InputDecoration(labelText: 'Monthly salary (ETB)'),
                    keyboardType: TextInputType.number,
                  ),
                if (compensation == 'CHAIR_RENTAL')
                  TextField(
                    controller: rentCtrl,
                    decoration: const InputDecoration(labelText: 'Weekly chair rent (ETB)'),
                    keyboardType: TextInputType.number,
                  ),
                SwitchListTile(
                  title: const Text('Available'),
                  value: available,
                  onChanged: (v) => setModal(() => available = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;

    final commission = double.tryParse(commissionCtrl.text) ?? 40;
    final salary = double.tryParse(salaryCtrl.text) ?? 0;
    final rent = double.tryParse(rentCtrl.text) ?? 0;

    final saved = existing == null
        ? await ApiService.createBarber(
            branchId: _branchId,
            fullName: nameCtrl.text,
            phone: phoneCtrl.text,
            compensationType: compensation,
            commissionRate: commission,
            monthlySalary: salary,
            chairRentWeekly: rent,
            isAvailable: available,
          )
        : await ApiService.updateBarber(
            barberId: existing.id,
            fullName: nameCtrl.text,
            phone: phoneCtrl.text,
            compensationType: compensation,
            commissionRate: commission,
            monthlySalary: salary,
            chairRentWeekly: rent,
            isAvailable: available,
          );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(saved != null ? 'Barber saved' : 'Could not save barber')),
    );
    _loadAll();
  }

  Future<void> _toggleBarberAvailable(AdminBarberDto barber) async {
    if (!_canManageBarbers) return;
    final saved = await ApiService.updateBarber(
      barberId: barber.id,
      fullName: barber.fullName,
      phone: barber.phone,
      compensationType: barber.compensationType,
      commissionRate: barber.commissionRate,
      monthlySalary: barber.monthlySalary,
      chairRentWeekly: barber.chairRentWeekly,
      isAvailable: !barber.available,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved != null
              ? (barber.available ? 'Barber deactivated' : 'Barber activated')
              : 'Could not update barber',
        ),
      ),
    );
    if (saved != null) _loadAll();
  }

  Future<void> _saveSchedules() async {
    if (_selectedBarber == null || !_canManageBarbers) return;
    final entries = _schedules
        .map((s) => {
              'dayOfWeek': s.dayOfWeek,
              'startTime': s.startTime,
              'endTime': s.endTime,
              'active': s.active,
            })
        .toList();
    final saved = await ApiService.replaceBarberSchedules(_selectedBarber!.id, entries);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(saved.isNotEmpty ? 'Schedule updated' : 'Could not save schedule')),
    );
  }

  Future<void> _pickTime(int index, {required bool start}) async {
    final s = _schedules[index];
    final parts = (start ? s.startTime : s.endTime).split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 8,
      minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      _schedules[index] = ScheduleDto(
        id: s.id,
        dayOfWeek: s.dayOfWeek,
        dayLabel: s.dayLabel,
        startTime: start ? formatted : s.startTime,
        endTime: start ? s.endTime : formatted,
        active: s.active,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final sub = _subscription;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Text('Branch:', style: TextStyle(color: Colors.grey)),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _branches.any((b) => b.id == _branchId) ? _branchId : null,
                  hint: const Text('Select branch'),
                  items: _branches
                      .map((b) => DropdownMenuItem(value: b.id, child: Text('${b.name} (${b.area})')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      context.read<AppBranchState>().selectBranch(v);
                      setState(() => _branchId = v);
                      _loadAll();
                    }
                  },
                ),
              ),
              IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
            ],
          ),
        ),
        if (sub != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(
              '${sub.planName}: ${sub.activeBarbers}/${sub.maxBarbers} barbers'
              '${_atBarberLimit ? ' — limit reached' : ''}',
              style: TextStyle(fontSize: 12, color: _atBarberLimit ? Colors.orange : Colors.grey),
            ),
          ),
        TabBar(
          controller: _innerTabController,
          indicatorColor: Colors.amber,
          labelColor: Colors.amber,
          tabs: const [
            Tab(text: 'Services'),
            Tab(text: 'Barbers'),
            Tab(text: 'Schedules'),
          ],
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: Colors.amber))
              : TabBarView(
                  controller: _innerTabController,
                  children: [
                    _buildServicesTab(),
                    _buildBarbersTab(),
                    _buildSchedulesTab(),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildServicesTab() {
    return Column(
      children: [
        if (_canManageServices)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _showServiceDialog(),
              icon: const Icon(Icons.add, color: Colors.amber),
              label: const Text('Add Service', style: TextStyle(color: Colors.amber)),
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _services.length,
            itemBuilder: (context, index) {
              final s = _services[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${s.durationMinutes} min • ${s.description}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${s.priceEtb.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.amber)),
                      if (_canManageServices) ...[
                        IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _showServiceDialog(existing: s)),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                          onPressed: () async {
                            await ApiService.deleteService(s.id);
                            _loadAll();
                          },
                        ),
                      ],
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

  Widget _buildBarbersTab() {
    return Column(
      children: [
        if (_canManageBarbers)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _atBarberLimit ? null : () => _showBarberDialog(),
              icon: Icon(Icons.person_add, color: _atBarberLimit ? Colors.grey : Colors.amber),
              label: Text(
                'Add Barber',
                style: TextStyle(color: _atBarberLimit ? Colors.grey : Colors.amber),
              ),
            ),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _barbers.length,
            itemBuilder: (context, index) {
              final b = _barbers[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(child: Text(b.fullName[0])),
                  title: Text(b.fullName),
                  subtitle: Text(
                    '${b.compensationType} • ★ ${b.rating.toStringAsFixed(1)} • ${b.available ? "Available" : "Off"}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(icon: const Icon(Icons.schedule, size: 18), onPressed: () => _loadSchedules(b)),
                      if (_canManageBarbers)
                        IconButton(
                          tooltip: b.available ? 'Deactivate' : 'Activate',
                          icon: Icon(
                            b.available ? Icons.toggle_on : Icons.toggle_off,
                            color: b.available ? Colors.green : Colors.grey,
                          ),
                          onPressed: () => _toggleBarberAvailable(b),
                        ),
                      if (_canManageBarbers)
                        IconButton(icon: const Icon(Icons.edit, size: 18), onPressed: () => _showBarberDialog(existing: b)),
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

  Widget _buildSchedulesTab() {
    if (_selectedBarber == null) {
      return const Center(child: Text('Select a barber from the Barbers tab', style: TextStyle(color: Colors.grey)));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${_selectedBarber!.fullName} schedule', style: const TextStyle(fontWeight: FontWeight.bold)),
              if (_canManageBarbers) ElevatedButton(onPressed: _saveSchedules, child: const Text('Save')),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _schedules.length,
            itemBuilder: (context, index) {
              final s = _schedules[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: SwitchListTile(
                  title: Text(s.dayLabel),
                  subtitle: Row(
                    children: [
                      TextButton(
                        onPressed: _canManageBarbers ? () => _pickTime(index, start: true) : null,
                        child: Text(s.startTime),
                      ),
                      const Text('–'),
                      TextButton(
                        onPressed: _canManageBarbers ? () => _pickTime(index, start: false) : null,
                        child: Text(s.endTime),
                      ),
                    ],
                  ),
                  value: s.active,
                  onChanged: !_canManageBarbers
                      ? null
                      : (v) => setState(() {
                            _schedules[index] = ScheduleDto(
                              id: s.id,
                              dayOfWeek: s.dayOfWeek,
                              dayLabel: s.dayLabel,
                              startTime: s.startTime,
                              endTime: s.endTime,
                              active: v,
                            );
                          }),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
