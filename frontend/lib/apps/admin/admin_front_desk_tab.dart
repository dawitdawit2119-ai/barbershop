import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/offline_cache_service.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/widgets/appointment_checkout_sheet.dart';
import '../../core/widgets/empty_state.dart';

/// Reception / cashier workflow: book on behalf, walk-ins, check-in, no-show, checkout.
class AdminFrontDeskTab extends StatefulWidget {
  const AdminFrontDeskTab({super.key});

  @override
  State<AdminFrontDeskTab> createState() => _AdminFrontDeskTabState();
}

class _AdminFrontDeskTabState extends State<AdminFrontDeskTab> {
  List<AppointmentSummary> _appointments = [];
  List<QueueItem> _queue = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final branchId = context.read<AppBranchState>().selectedBranchId;
    await OfflineSyncService.replayPendingActions();
    if (!mounted) return;

    final barbers = await ApiService.listAdminBarbers(branchId);
    if (!mounted) return;

    final queueFuture = ApiService.getActiveQueue(branchId);
    final results = barbers.isEmpty
        ? <List<AppointmentSummary>>[]
        : await Future.wait(barbers.map((b) => ApiService.getBarberTodayAppointments(b.id)));

    final merged = <AppointmentSummary>[];
    for (final list in results) {
      merged.addAll(list);
    }
    merged.sort((a, b) {
      final at = a.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bt = b.startTime ?? DateTime.fromMillisecondsSinceEpoch(0);
      return at.compareTo(bt);
    });

    final queue = await queueFuture;
    if (mounted) {
      setState(() {
        _appointments = merged;
        _queue = queue;
        _loading = false;
      });
    }
  }

  bool get _canOperate {
    final session = context.read<AuthState>().session;
    return session?.access.canOperateFrontDesk == true;
  }

  Future<void> _updateStatus(AppointmentSummary appt, String status) async {
    final updated = await ApiService.updateAppointmentStatus(appt.id, status);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(updated != null ? '${appt.customerName} → $status' : 'Could not update appointment')),
    );
    if (updated != null) _load();
  }

  Future<void> _checkout(AppointmentSummary appt) async {
    var target = appt;
    if (appt.status != 'IN_SERVICE') {
      await _updateStatus(appt, 'IN_SERVICE');
      if (!mounted) return;
      target = appt.copyWithStatus('IN_SERVICE');
    }
    final ok = await showAppointmentCheckoutSheet(context, target);
    if (!mounted) return;
    if (ok == true) _load();
  }

  Future<void> _reschedule(AppointmentSummary appt) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: appt.startTime ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 60)),
    );
    if (picked == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(appt.startTime ?? DateTime.now().add(const Duration(hours: 1))),
    );
    if (time == null || !mounted) return;
    final start = DateTime(picked.year, picked.month, picked.day, time.hour, time.minute);
    final updated = await ApiService.rescheduleAppointment(appointmentId: appt.id, startTime: start);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(updated != null ? 'Rescheduled ${appt.customerName}' : 'Reschedule failed')),
    );
    if (updated != null) _load();
  }

  Future<void> _addWalkIn() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: '+251');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Add walk-in to queue'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Customer name')),
            TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone'), keyboardType: TextInputType.phone),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final result = await ApiService.joinQueue(branchId, nameCtrl.text.trim(), phoneCtrl.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Walk-in added' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _bookForCustomer() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final catalog = await ApiService.getBookingCatalog(branchId);
    if (!mounted) return;
    if (catalog == null || catalog.services.isEmpty || catalog.barbers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No catalog for this branch')));
      return;
    }

    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: '+251');
    String serviceId = catalog.services.first.id;
    String barberId = catalog.barbers.first.id;
    DateTime? selectedSlot;
    List<DateTime> slots = [];

    final booked = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Book for customer'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Full name')),
                  TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone'), keyboardType: TextInputType.phone),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: serviceId,
                    decoration: const InputDecoration(labelText: 'Service'),
                    items: catalog.services
                        .map((s) => DropdownMenuItem(value: s.id, child: Text('${s.name} (${s.priceEtb.toStringAsFixed(0)} ETB)')))
                        .toList(),
                    onChanged: (v) async {
                      if (v == null) return;
                      serviceId = v;
                      slots = await ApiService.getAvailableSlots(barberId, serviceId, DateTime.now());
                      selectedSlot = slots.isNotEmpty ? slots.first : null;
                      setDialogState(() {});
                    },
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: barberId,
                    decoration: const InputDecoration(labelText: 'Barber'),
                    items: catalog.barbers.map((b) => DropdownMenuItem(value: b.id, child: Text(b.fullName))).toList(),
                    onChanged: (v) async {
                      if (v == null) return;
                      barberId = v;
                      slots = await ApiService.getAvailableSlots(barberId, serviceId, DateTime.now());
                      selectedSlot = slots.isNotEmpty ? slots.first : null;
                      setDialogState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () async {
                      slots = await ApiService.getAvailableSlots(barberId, serviceId, DateTime.now());
                      selectedSlot = slots.isNotEmpty ? slots.first : null;
                      setDialogState(() {});
                    },
                    child: Text(selectedSlot == null
                        ? 'Load today\'s slots'
                        : 'Slot: ${DateFormat('HH:mm').format(selectedSlot!.toLocal())}'),
                  ),
                  if (slots.isNotEmpty)
                    SizedBox(
                      height: 120,
                      child: ListView(
                        children: slots.take(12).map((s) {
                          final selected = selectedSlot == s;
                          return ListTile(
                            dense: true,
                            title: Text(DateFormat('EEE HH:mm').format(s.toLocal())),
                            trailing: selected ? const Icon(Icons.check, color: Colors.amber) : null,
                            onTap: () => setDialogState(() => selectedSlot = s),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Book')),
          ],
        ),
      ),
    );

    if (booked != true || !mounted) return;
    if (phoneCtrl.text.trim().length < 8 || selectedSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Phone and slot required')));
      return;
    }

    final customer = await ApiService.lookupOrCreateCustomer(
      phone: phoneCtrl.text.trim(),
      fullName: nameCtrl.text.trim().isEmpty ? 'Walk-in Guest' : nameCtrl.text.trim(),
    );
    if (!mounted) return;
    if (customer == null || customer['id'] == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not resolve customer')));
      return;
    }

    final result = await ApiService.createBooking(
      branchId: branchId,
      barberId: barberId,
      serviceId: serviceId,
      startTime: selectedSlot!,
      customerId: customer['id'].toString(),
      notes: 'Booked by front desk',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Booking created' : (result.error ?? 'Booking failed'))),
    );
    if (result.isSuccess) _load();
  }

  Widget? _actionButton(AppointmentSummary appt) {
    if (!_canOperate || appt.status == 'COMPLETED' || appt.status == 'CANCELLED' || appt.status == 'NO_SHOW') {
      return null;
    }

    return PopupMenuButton<String>(
      onSelected: (value) async {
        switch (value) {
          case 'checkin':
            await _updateStatus(appt, 'ARRIVED');
            break;
          case 'start':
            await _updateStatus(appt, 'IN_SERVICE');
            break;
          case 'checkout':
            await _checkout(appt);
            break;
          case 'noshow':
            await _updateStatus(appt, 'NO_SHOW');
            break;
          case 'reschedule':
            await _reschedule(appt);
            break;
        }
      },
      itemBuilder: (_) => [
        if (appt.status == 'BOOKED' || appt.status == 'PENDING_PAYMENT')
          const PopupMenuItem(value: 'checkin', child: Text('Check in')),
        if (appt.status == 'ARRIVED' || appt.status == 'BOOKED' || appt.status == 'PENDING_PAYMENT')
          const PopupMenuItem(value: 'start', child: Text('Start service')),
        if (appt.status == 'IN_SERVICE' || appt.status == 'ARRIVED')
          const PopupMenuItem(value: 'checkout', child: Text('Checkout')),
        if (appt.status == 'BOOKED' || appt.status == 'PENDING_PAYMENT' || appt.status == 'ARRIVED') ...[
          const PopupMenuItem(value: 'noshow', child: Text('Mark no-show')),
          const PopupMenuItem(value: 'reschedule', child: Text('Reschedule')),
        ],
      ],
      child: const Chip(label: Text('Actions'), avatar: Icon(Icons.more_horiz, size: 16)),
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
          if (_canOperate)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                  onPressed: _bookForCustomer,
                  icon: const Icon(Icons.event_available),
                  label: const Text('Book for customer'),
                ),
                OutlinedButton.icon(
                  onPressed: _addWalkIn,
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('Add walk-in'),
                ),
              ],
            ),
          const SizedBox(height: 16),
          Text('Walk-in queue (${_queue.length})', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
          const SizedBox(height: 8),
          if (_queue.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: SizedBox(
                height: 120,
                child: KEmptyState(
                  icon: Icons.person_add_alt,
                  title: 'No one waiting',
                  description: 'Add a walk-in when a guest arrives without a booking.',
                ),
              ),
            )
          else
            ..._queue.map(
              (q) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(q.customerName),
                  subtitle: Text('#${q.queueNumber} • ${q.status} • ~${q.estimatedWaitMinutes} min'),
                  trailing: _canOperate
                      ? TextButton(
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final result = await ApiService.updateQueueStatus(q.id, 'IN_CHAIR');
                            if (!mounted) return;
                            if (!result.isSuccess) {
                              await OfflineCacheService.enqueueSync({
                                'type': 'update_queue',
                                'queueId': q.id,
                                'status': 'IN_CHAIR',
                              });
                              if (!mounted) return;
                              messenger.showSnackBar(
                                const SnackBar(content: Text('Offline — seat queued')),
                              );
                            }
                            _load();
                          },
                          child: const Text('Seat'),
                        )
                      : null,
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text('Today\'s appointments (${_appointments.length})',
              style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
          const SizedBox(height: 8),
          if (_appointments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: Text('No appointments today', style: TextStyle(color: Colors.grey))),
            )
          else
            ..._appointments.map((appt) {
              final action = _actionButton(appt);
              return Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(appt.customerName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    '${appt.serviceName} • ${appt.barberName ?? 'Barber'} • ${appt.startTime != null ? DateFormat('HH:mm').format(appt.startTime!) : '--:--'} • ${appt.status}',
                  ),
                  trailing: action,
                ),
              );
            }),
        ],
      ),
    );
  }
}

extension on AppointmentSummary {
  AppointmentSummary copyWithStatus(String status) {
    return AppointmentSummary(
      id: id,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      serviceName: serviceName,
      durationMinutes: durationMinutes,
      servicePriceEtb: servicePriceEtb,
      startTime: startTime,
      status: status,
      notes: notes,
      barberId: barberId,
      barberName: barberName,
    );
  }
}
