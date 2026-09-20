import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_widgets.dart';

class BarberAvailabilityPanel extends StatefulWidget {
  const BarberAvailabilityPanel({super.key});

  @override
  State<BarberAvailabilityPanel> createState() => _BarberAvailabilityPanelState();
}

class _BarberAvailabilityPanelState extends State<BarberAvailabilityPanel> {
  static const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

  List<ScheduleDto> _schedules = [];
  List<BarberScheduleBreak> _breaks = [];
  List<BarberTimeOff> _timeOff = [];
  bool _available = true;
  bool _loading = true;
  bool _expanded = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _dayName(int dayOfWeek) {
    if (dayOfWeek < 1 || dayOfWeek > 7) return 'Day $dayOfWeek';
    return _dayNames[dayOfWeek - 1];
  }

  List<ScheduleDto> _defaultWeek() {
    return List.generate(7, (i) {
      final day = i + 1;
      final weekend = day >= 6;
      return ScheduleDto(
        id: '',
        dayOfWeek: day,
        dayLabel: ScheduleDto.weekdayName(day),
        startTime: weekend ? '10:00' : '09:00',
        endTime: weekend ? '18:00' : '19:00',
        active: !weekend || day == 6,
      );
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getMyBarberSchedules(),
      ApiService.getMyBarberBreaks(),
      ApiService.getMyBarberTimeOff(),
      ApiService.getMyBarberAvailability(),
    ]);
    if (!mounted) return;
    final schedules = results[0] as List<ScheduleDto>;
    final available = results[3] as bool?;
    setState(() {
      _schedules = schedules.isEmpty ? _defaultWeek() : schedules;
      _breaks = results[1] as List<BarberScheduleBreak>;
      _timeOff = results[2] as List<BarberTimeOff>;
      if (available != null) _available = available;
      _loading = false;
    });
  }

  Future<void> _toggleAvailable(bool value) async {
    final result = await ApiService.setMyBarberAvailability(value);
    if (!mounted) return;
    if (result.isSuccess) {
      setState(() => _available = value);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Could not update availability')),
      );
    }
  }

  Future<TimeOfDay?> _pickTime(TimeOfDay initial) {
    return showTimePicker(
      context: context,
      initialTime: initial,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.dark(primary: KemekemColors.goldBright),
        ),
        child: child!,
      ),
    );
  }

  TimeOfDay _parseHm(String value) {
    final parts = value.split(':');
    final h = int.tryParse(parts.first) ?? 9;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _fmtHm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> _editScheduleTimes(int idx) async {
    final s = _schedules[idx];
    final start = await _pickTime(_parseHm(s.startTime));
    if (start == null || !mounted) return;
    final end = await _pickTime(_parseHm(s.endTime));
    if (end == null || !mounted) return;
    setState(() {
      _schedules[idx] = ScheduleDto(
        id: s.id,
        dayOfWeek: s.dayOfWeek,
        dayLabel: s.dayLabel.isNotEmpty ? s.dayLabel : ScheduleDto.weekdayName(s.dayOfWeek),
        startTime: _fmtHm(start),
        endTime: _fmtHm(end),
        active: s.active,
      );
    });
  }

  Future<void> _saveSchedules() async {
    setState(() => _saving = true);
    final entries = _schedules
        .map((s) => {
              'dayOfWeek': s.dayOfWeek,
              'startTime': s.startTime,
              'endTime': s.endTime,
              'active': s.active,
            })
        .toList();
    final updated = await ApiService.replaceMyBarberSchedules(entries);
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (updated.isNotEmpty) _schedules = updated;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(updated.isNotEmpty ? 'Weekly schedule saved' : 'Could not save schedule')),
    );
  }

  Future<void> _addBreak() async {
    int day = DateTime.now().weekday;
    var start = const TimeOfDay(hour: 12, minute: 0);
    var end = const TimeOfDay(hour: 13, minute: 0);
    final labelCtrl = TextEditingController(text: 'Lunch');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Add break'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: day,
                decoration: const InputDecoration(labelText: 'Day'),
                items: List.generate(
                  7,
                  (i) => DropdownMenuItem(value: i + 1, child: Text(_dayNames[i])),
                ),
                onChanged: (v) => setDialog(() => day = v ?? day),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start'),
                trailing: Text(_fmtHm(start)),
                onTap: () async {
                  final picked = await showTimePicker(context: ctx, initialTime: start);
                  if (picked != null) setDialog(() => start = picked);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('End'),
                trailing: Text(_fmtHm(end)),
                onTap: () async {
                  final picked = await showTimePicker(context: ctx, initialTime: end);
                  if (picked != null) setDialog(() => end = picked);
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
    final result = await ApiService.addMyBarberBreak(
      dayOfWeek: day,
      startTime: _fmtHm(start),
      endTime: _fmtHm(end),
      label: labelCtrl.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Break added' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _addTimeOff() async {
    DateTime start = DateTime.now().add(const Duration(days: 1));
    DateTime end = start;
    final reasonCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Request time off'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: const Text('Start'),
                subtitle: Text(DateFormat.yMMMd().format(start)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: start,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setDialog(() => start = picked);
                },
              ),
              ListTile(
                title: const Text('End'),
                subtitle: Text(DateFormat.yMMMd().format(end)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: ctx,
                    initialDate: end,
                    firstDate: start,
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setDialog(() => end = picked);
                },
              ),
              TextField(controller: reasonCtrl, decoration: const InputDecoration(labelText: 'Reason')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );

    if (ok != true || !mounted) return;
    final result = await ApiService.addMyBarberTimeOff(
      startDate: start,
      endDate: end,
      reason: reasonCtrl.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Time off saved' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    return KCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Row(
              children: [
                const Icon(Icons.calendar_month_rounded, color: KemekemColors.goldBright, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('MY AVAILABILITY', style: kemekemLabel(color: KemekemColors.goldBright))),
                Switch(
                  value: _available,
                  activeThumbColor: KemekemColors.goldBright,
                  onChanged: _toggleAvailable,
                ),
                Icon(_expanded ? Icons.expand_less : Icons.expand_more, color: KemekemColors.textMuted),
              ],
            ),
          ),
          Text(
            _available ? 'Accepting bookings' : 'Hidden from booking',
            style: TextStyle(
              color: _available ? KemekemColors.success : KemekemColors.textMuted,
              fontSize: 11,
            ),
          ),
          if (_expanded) ...[
            const SizedBox(height: 12),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(color: KemekemColors.goldBright),
                ),
              )
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Weekly hours', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  TextButton(
                    onPressed: _saving ? null : _saveSchedules,
                    child: Text(_saving ? 'Saving…' : 'Save'),
                  ),
                ],
              ),
              ..._schedules.asMap().entries.map((entry) {
                final idx = entry.key;
                final s = entry.value;
                final label = s.dayLabel.isNotEmpty ? s.dayLabel : ScheduleDto.weekdayName(s.dayOfWeek);
                return SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(label, style: const TextStyle(fontSize: 13)),
                  subtitle: InkWell(
                    onTap: s.active ? () => _editScheduleTimes(idx) : null,
                    child: Text(
                      '${s.startTime} – ${s.endTime}${s.active ? ' · tap to edit' : ''}',
                      style: const TextStyle(fontSize: 11, color: KemekemColors.goldBright),
                    ),
                  ),
                  value: s.active,
                  onChanged: (v) => setState(() {
                    _schedules[idx] = ScheduleDto(
                      id: s.id,
                      dayOfWeek: s.dayOfWeek,
                      dayLabel: label,
                      startTime: s.startTime,
                      endTime: s.endTime,
                      active: v,
                    );
                  }),
                );
              }),
              const Divider(height: 24),
              Row(
                children: [
                  const Text('Breaks', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.add, size: 18), onPressed: _addBreak),
                ],
              ),
              if (_breaks.isEmpty)
                const Text('No recurring breaks', style: TextStyle(color: KemekemColors.textMuted, fontSize: 12))
              else
                ..._breaks.map(
                  (b) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(b.label ?? 'Break', style: const TextStyle(fontSize: 13)),
                    subtitle: Text(
                      '${_dayName(b.dayOfWeek)} · ${b.startTime}–${b.endTime}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                      onPressed: () async {
                        await ApiService.deleteMyBarberBreak(b.id);
                        _load();
                      },
                    ),
                  ),
                ),
              const Divider(height: 24),
              Row(
                children: [
                  const Text('Time off', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const Spacer(),
                  IconButton(icon: const Icon(Icons.add, size: 18), onPressed: _addTimeOff),
                ],
              ),
              if (_timeOff.isEmpty)
                const Text('No upcoming time off', style: TextStyle(color: KemekemColors.textMuted, fontSize: 12))
              else
                ..._timeOff.map(
                  (t) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(DateFormat.yMMMd().format(t.startDate), style: const TextStyle(fontSize: 13)),
                    subtitle: Text(
                      '${DateFormat.yMMMd().format(t.endDate)}${t.reason != null ? ' · ${t.reason}' : ''}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 16, color: Colors.redAccent),
                      onPressed: () async {
                        await ApiService.deleteMyBarberTimeOff(t.id);
                        _load();
                      },
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
