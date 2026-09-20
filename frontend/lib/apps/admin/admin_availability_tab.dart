import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/rbac/rbac.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';

class AdminAvailabilityTab extends StatefulWidget {
  const AdminAvailabilityTab({super.key});

  @override
  State<AdminAvailabilityTab> createState() => _AdminAvailabilityTabState();
}

class _AdminAvailabilityTabState extends State<AdminAvailabilityTab> {
  List<BranchHoliday> _holidays = [];
  List<AdminBarberDto> _barbers = [];
  String? _selectedBarberId;
  List<BarberScheduleBreak> _breaks = [];
  List<BarberTimeOff> _timeOff = [];
  bool _loading = true;
  String? _loadedBranchId;

  static const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.watch<AppBranchState>().selectedBranchId;
    if (_loadedBranchId == branchId) return;
    _loadedBranchId = branchId;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final results = await Future.wait([
      ApiService.listBranchHolidays(branchId),
      ApiService.listAdminBarbers(branchId),
    ]);
    if (!mounted) return;
    final barbers = results[1] as List<AdminBarberDto>;
    final barberId = _selectedBarberId != null && barbers.any((b) => b.id == _selectedBarberId)
        ? _selectedBarberId
        : (barbers.isNotEmpty ? barbers.first.id : null);

    List<BarberScheduleBreak> breaks = [];
    List<BarberTimeOff> timeOff = [];
    if (barberId != null) {
      final barberResults = await Future.wait([
        ApiService.listAdminBarberBreaks(barberId),
        ApiService.listAdminBarberTimeOff(barberId),
      ]);
      breaks = barberResults[0] as List<BarberScheduleBreak>;
      timeOff = barberResults[1] as List<BarberTimeOff>;
    }

    if (!mounted) return;
    setState(() {
      _holidays = results[0] as List<BranchHoliday>;
      _barbers = barbers;
      _selectedBarberId = barberId;
      _breaks = breaks;
      _timeOff = timeOff;
      _loading = false;
    });
  }

  Future<void> _selectBarber(String? barberId) async {
    if (barberId == null) return;
    setState(() {
      _selectedBarberId = barberId;
      _loading = true;
    });
    final results = await Future.wait([
      ApiService.listAdminBarberBreaks(barberId),
      ApiService.listAdminBarberTimeOff(barberId),
    ]);
    if (!mounted) return;
    setState(() {
      _breaks = results[0] as List<BarberScheduleBreak>;
      _timeOff = results[1] as List<BarberTimeOff>;
      _loading = false;
    });
  }

  Future<void> _addHoliday() async {
    final nameCtrl = TextEditingController();
    DateTime selectedDate = DateTime.now().add(const Duration(days: 7));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Branch holiday'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Holiday name')),
              ListTile(
                title: const Text('Date'),
                subtitle: Text(DateFormat.yMMMd().format(selectedDate)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: selectedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (picked != null) setDialogState(() => selectedDate = picked);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );

    if (ok != true || nameCtrl.text.trim().isEmpty || !mounted) return;

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final result = await ApiService.addBranchHoliday(
      branchId: branchId,
      name: nameCtrl.text.trim(),
      holidayDate: selectedDate,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Holiday added' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _deleteHoliday(BranchHoliday holiday) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: Text('Remove ${holiday.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await ApiService.deleteBranchHoliday(holiday.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Holiday removed' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _addBreak() async {
    if (_selectedBarberId == null) return;
    var dayOfWeek = 1;
    var start = const TimeOfDay(hour: 12, minute: 0);
    var end = const TimeOfDay(hour: 13, minute: 0);
    final labelCtrl = TextEditingController(text: 'Lunch');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Add break'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                key: ValueKey(dayOfWeek),
                initialValue: dayOfWeek,
                decoration: const InputDecoration(labelText: 'Day'),
                items: List.generate(
                  7,
                  (i) => DropdownMenuItem(value: i + 1, child: Text(_dayNames[i])),
                ),
                onChanged: (v) => setDialogState(() => dayOfWeek = v ?? 1),
              ),
              ListTile(
                title: const Text('Start'),
                subtitle: Text(start.format(ctx)),
                onTap: () async {
                  final picked = await showTimePicker(context: ctx, initialTime: start);
                  if (picked != null) setDialogState(() => start = picked);
                },
              ),
              ListTile(
                title: const Text('End'),
                subtitle: Text(end.format(ctx)),
                onTap: () async {
                  final picked = await showTimePicker(context: ctx, initialTime: end);
                  if (picked != null) setDialogState(() => end = picked);
                },
              ),
              TextField(controller: labelCtrl, decoration: const InputDecoration(labelText: 'Label')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    String fmt(TimeOfDay t) =>
        '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    final result = await ApiService.addAdminBarberBreak(
      barberId: _selectedBarberId!,
      dayOfWeek: dayOfWeek,
      startTime: fmt(start),
      endTime: fmt(end),
      label: labelCtrl.text.trim().isEmpty ? null : labelCtrl.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Break added' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _selectBarber(_selectedBarberId);
  }

  Future<void> _addTimeOff() async {
    if (_selectedBarberId == null) return;
    DateTime start = DateTime.now().add(const Duration(days: 1));
    DateTime end = start;
    final reasonCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Add time off'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Start date'),
                subtitle: Text(DateFormat.yMMMd().format(start)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: start,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (picked != null) setDialogState(() => start = picked);
                },
              ),
              ListTile(
                title: const Text('End date'),
                subtitle: Text(DateFormat.yMMMd().format(end)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: end.isBefore(start) ? start : end,
                    firstDate: start,
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (picked != null) setDialogState(() => end = picked);
                },
              ),
              TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final result = await ApiService.addAdminBarberTimeOff(
      barberId: _selectedBarberId!,
      startDate: start,
      endDate: end.isBefore(start) ? start : end,
      reason: reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Time off added' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _selectBarber(_selectedBarberId);
  }

  @override
  Widget build(BuildContext context) {
    final canManage = context.watch<AuthState>().session?.access.can(PermissionCodes.servicesManage) == true;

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
              const Text('Branch holidays', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
              const Spacer(),
              if (canManage) IconButton(icon: const Icon(Icons.add, color: Colors.amber), onPressed: _addHoliday),
            ],
          ),
          if (_holidays.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No holidays scheduled')))
          else
            ..._holidays.map(
              (h) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(h.name),
                  subtitle: Text(DateFormat.yMMMEd().format(h.holidayDate)),
                  trailing: canManage
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                          onPressed: () => _deleteHoliday(h),
                        )
                      : null,
                ),
              ),
            ),
          const SizedBox(height: 20),
          const Text('Barber breaks & time off', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
          const SizedBox(height: 8),
          if (_barbers.isEmpty)
            const Text('No barbers in this branch', style: TextStyle(color: Colors.grey))
          else ...[
            DropdownButtonFormField<String>(
              key: ValueKey(_selectedBarberId),
              initialValue: _selectedBarberId,
              decoration: const InputDecoration(labelText: 'Barber'),
              items: _barbers
                  .map((b) => DropdownMenuItem(value: b.id, child: Text(b.fullName)))
                  .toList(),
              onChanged: _selectBarber,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Breaks', style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                if (canManage && _selectedBarberId != null)
                  IconButton(icon: const Icon(Icons.add, color: Colors.amber), onPressed: _addBreak),
              ],
            ),
            if (_breaks.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No breaks', style: TextStyle(color: Colors.grey)),
              )
            else
              ..._breaks.map(
                (b) => Card(
                  color: Colors.grey.shade900,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text('${_dayNames[b.dayOfWeek - 1]} ${b.startTime}–${b.endTime}'),
                    subtitle: Text(b.label ?? 'Break'),
                    trailing: canManage
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                            onPressed: () async {
                              final result = await ApiService.deleteAdminBarberBreak(b.id);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(result.isSuccess ? 'Break removed' : (result.error ?? 'Failed'))),
                              );
                              if (result.isSuccess) _selectBarber(_selectedBarberId);
                            },
                          )
                        : null,
                  ),
                ),
              ),
            Row(
              children: [
                const Text('Time off', style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                if (canManage && _selectedBarberId != null)
                  IconButton(icon: const Icon(Icons.add, color: Colors.amber), onPressed: _addTimeOff),
              ],
            ),
            if (_timeOff.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No time off', style: TextStyle(color: Colors.grey)),
              )
            else
              ..._timeOff.map(
                (t) => Card(
                  color: Colors.grey.shade900,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${DateFormat.yMMMd().format(t.startDate)} – ${DateFormat.yMMMd().format(t.endDate)}',
                    ),
                    subtitle: Text(t.reason ?? 'Time off'),
                    trailing: canManage
                        ? IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                            onPressed: () async {
                              final result = await ApiService.deleteAdminBarberTimeOff(t.id);
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(result.isSuccess ? 'Time off removed' : (result.error ?? 'Failed'))),
                              );
                              if (result.isSuccess) _selectBarber(_selectedBarberId);
                            },
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
