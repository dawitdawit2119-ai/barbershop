import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_result.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/offline_cache_service.dart';
import '../../core/services/offline_sync_coordinator.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/a11y.dart';
import '../../core/widgets/appointment_checkout_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_confirm_dialog.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/offline_sync_banner.dart';
import '../../core/widgets/skeletons.dart';
import 'front_desk_booking_sheet.dart';
import 'widgets/admin_states.dart';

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
  String? _error;
  String? _loadedBranchId;
  final Set<String> _busy = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branch = context.watch<AppBranchState>();
    if (!branch.hasBranch) return;
    if (_loadedBranchId == branch.selectedBranchId) return;
    _loadedBranchId = branch.selectedBranchId;
    _load();
  }

  Future<void> _load() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    if (branchId.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final sync = context.read<OfflineSyncCoordinator>();
      if (sync.isOnline && sync.pendingCount > 0) {
        await sync.syncNow();
      }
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
      if (!mounted) return;
      setState(() {
        _appointments = merged;
        _queue = queue;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = UserMessages.friendly(e.toString()));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _canOperate {
    final session = context.read<AuthState>().session;
    return session?.access.canOperateFrontDesk == true;
  }

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    showKemekemToast(context, message: message, isError: isError);
  }

  Future<void> _updateStatus(AppointmentSummary appt, String status, {String? confirmTitle, String? confirmMessage}) async {
    if (_busy.contains(appt.id)) return;
    if (confirmTitle != null) {
      final ok = await showKConfirmDialog(
        context,
        title: confirmTitle,
        message: confirmMessage ?? '',
        confirmLabel: 'Confirm',
        destructive: true,
        icon: Icons.person_off_outlined,
      );
      if (!ok || !mounted) return;
    }

    setState(() => _busy.add(appt.id));
    final result = await ApiService.updateAppointmentStatusResult(appt.id, status);
    if (!mounted) return;
    setState(() => _busy.remove(appt.id));

    final label = status.replaceAll('_', ' ').toLowerCase();
    if (result.isSuccess) {
      _toast('${appt.customerName} → $label');
      _load();
      return;
    }
    if (result.isNetworkError) {
      await OfflineCacheService.enqueueSync({
        'type': 'update_status',
        'appointmentId': appt.id,
        'status': status,
      });
      if (!mounted) return;
      await context.read<OfflineSyncCoordinator>().refreshCounts();
      _toast(UserMessages.offlineQueued);
      return;
    }
    _toast(UserMessages.friendly(result.error, fallback: "Couldn't update ${appt.customerName}."), isError: true);
  }

  Future<void> _checkout(AppointmentSummary appt) async {
    // Do not flip the status beforehand: the complete endpoint moves the appointment
    // through IN_SERVICE → COMPLETED itself, so a cancelled sheet leaves nothing changed.
    final outcome = await showAppointmentCheckoutSheet(context, appt, queueOfflineOnFailure: true);
    if (!mounted || !outcome.didSomething) return;
    if (outcome.isQueued) {
      await context.read<OfflineSyncCoordinator>().refreshCounts();
      _toast(UserMessages.offlineQueued);
    } else if (outcome.isCompleted) {
      _toast('${appt.customerName} checked out');
    }
    _load();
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
    if (updated != null) {
      _toast('Rescheduled ${appt.customerName}');
      _load();
    } else {
      _toast("Couldn't reschedule. The slot may already be taken.", isError: true);
    }
  }

  Future<void> _addWalkIn() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController(text: '+251');
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KemekemColors.surfaceElevated,
        title: const Text('Add walk-in to queue', maxLines: 1, overflow: TextOverflow.ellipsis),
        content: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Customer name'),
                validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the customer name' : null,
              ),
              TextFormField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone'),
                keyboardType: TextInputType.phone,
                validator: validateEthiopianPhone,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() != true) return;
              Navigator.pop(ctx, true);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final result = await ApiService.joinQueue(
      branchId,
      nameCtrl.text.trim(),
      normalizeEthiopianPhone(phoneCtrl.text.trim()),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    if (!mounted) return;
    if (result.isSuccess) {
      _toast('Walk-in added');
      _load();
    } else {
      _toast(UserMessages.friendly(result.error, fallback: "Couldn't add the walk-in."), isError: true);
    }
  }

  Future<void> _bookForCustomer() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final catalog = await ApiService.getBookingCatalog(branchId);
    if (!mounted) return;
    if (catalog == null || catalog.services.isEmpty || catalog.barbers.isEmpty) {
      _toast('This branch has no services or barbers to book yet.', isError: true);
      return;
    }
    final booked = await showFrontDeskBookingSheet(context, branchId: branchId, catalog: catalog);
    if (!mounted || !booked) return;
    _toast('Booking created');
    _load();
  }

  Future<void> _seatWalkIn(QueueItem q) async {
    if (_busy.contains(q.id)) return;
    setState(() => _busy.add(q.id));
    final ApiResult<void> result = await ApiService.updateQueueStatus(q.id, 'IN_CHAIR');
    if (!mounted) return;
    setState(() => _busy.remove(q.id));
    if (result.isSuccess) {
      _toast('${q.customerName} seated');
      _load();
      return;
    }
    if (result.isNetworkError) {
      await OfflineCacheService.enqueueSync({
        'type': 'update_queue',
        'queueId': q.id,
        'status': 'IN_CHAIR',
      });
      if (!mounted) return;
      await context.read<OfflineSyncCoordinator>().refreshCounts();
      _toast(UserMessages.offlineQueued);
      return;
    }
    _toast(UserMessages.friendly(result.error, fallback: "Couldn't seat ${q.customerName}."), isError: true);
  }

  Widget? _actionButton(AppointmentSummary appt) {
    if (!_canOperate || appt.status == 'COMPLETED' || appt.status == 'CANCELLED' || appt.status == 'NO_SHOW') {
      return null;
    }
    if (_busy.contains(appt.id)) {
      return const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2));
    }

    return PopupMenuButton<String>(
      tooltip: 'Appointment actions',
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
            await _updateStatus(
              appt,
              'NO_SHOW',
              confirmTitle: 'Mark ${appt.customerName} as no-show?',
              confirmMessage: 'The appointment will be closed and the slot freed. This cannot be undone.',
            );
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

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.bold, color: KemekemColors.goldBright),
        ),
      );

  Widget _queueTile(QueueItem q) {
    final busy = _busy.contains(q.id);
    return Card(
      color: KemekemColors.surfaceElevated,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: ListTile(
        title: Text(q.customerName, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text('#${q.queueNumber} • ${q.status} • ~${q.estimatedWaitMinutes} min', maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: _canOperate
            ? (busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : TextButton(onPressed: () => _seatWalkIn(q), child: const Text('Seat')))
            : null,
      ),
    );
  }

  Widget _appointmentTile(AppointmentSummary appt) {
    final action = _actionButton(appt);
    final time = appt.startTime != null ? DateFormat('HH:mm').format(appt.startTime!) : '--:--';
    return Card(
      color: KemekemColors.surfaceElevated,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: ListTile(
        title: Text(appt.customerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          '${appt.serviceName} • ${appt.barberName ?? 'Barber'} • $time • ${appt.status.replaceAll('_', ' ')}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: action,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final branch = context.watch<AppBranchState>();
    if (!branch.hasBranch) {
      return AdminBranchRequiredState(loading: branch.loading);
    }
    if (_loading) {
      return const KSkeletonScreen(rows: 5, showStats: false);
    }
    if (_error != null) {
      return AdminErrorState(message: _error!, onRetry: _load);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(child: OfflineSyncBanner()),
          if (_canOperate)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: KemekemColors.goldBright, foregroundColor: Colors.black),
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
              ),
            ),
          SliverToBoxAdapter(
            child: KLiveAnnouncement(
              announcement: 'Walk-in queue: ${_queue.length} waiting',
              child: _sectionTitle('Walk-in queue (${_queue.length})'),
            ),
          ),
          if (_queue.isEmpty)
            const SliverToBoxAdapter(
              child: SizedBox(
                height: 140,
                child: KEmptyState(
                  icon: Icons.person_add_alt,
                  title: 'No one waiting',
                  description: 'Add a walk-in when a guest arrives without a booking.',
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: _queue.length,
              itemBuilder: (context, i) => KFadeSlideIn(index: i, child: _queueTile(_queue[i])),
            ),
          SliverToBoxAdapter(child: _sectionTitle("Today's appointments (${_appointments.length})")),
          if (_appointments.isEmpty)
            const SliverToBoxAdapter(
              child: SizedBox(
                height: 160,
                child: KEmptyState(
                  icon: Icons.event_note_outlined,
                  title: 'No appointments today',
                  description: 'Bookings for this branch will show up here as they come in.',
                ),
              ),
            )
          else
            SliverList.builder(
              itemCount: _appointments.length,
              itemBuilder: (context, i) => KFadeSlideIn(index: i, child: _appointmentTile(_appointments[i])),
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }
}
