import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_result.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/offline_cache_service.dart';
import '../../core/services/offline_sync_coordinator.dart';
import '../../core/services/queue_websocket_service.dart';
import '../../core/services/session_helpers.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/appointment_checkout_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_confirm_dialog.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/offline_sync_banner.dart';
import 'barber_availability_panel.dart';
import 'barber_portfolio_panel.dart';
import 'barber_queue_panel.dart';
import 'barber_quick_sale_sheet.dart';
import 'barber_reviews_panel.dart';
import 'barber_stepper.dart';
import 'customer_history_panel.dart';
import 'today_schedule_panel.dart';
import '../admin/admin_verifier_tab.dart';
import '../auth/account_settings_screen.dart';

/// Barber workspace — primary barber interface in the Flutter app.
class BarberHomeScreen extends StatefulWidget {
  const BarberHomeScreen({super.key});

  @override
  State<BarberHomeScreen> createState() => _BarberHomeScreenState();
}

class _BarberHomeScreenState extends State<BarberHomeScreen> {
  AppointmentSummary? _nextAppointment;
  List<AppointmentSummary> _todayAppointments = [];
  LiveShopStatus? _liveShop;
  StaffPayoutReport? _payout;
  bool _loading = true;
  String? _error;
  bool _scheduleExpanded = true;
  String? _barberId;
  Timer? _refreshTimer;
  final QueueWebSocketService _queueWs = QueueWebSocketService();
  bool _wsConnected = false;
  String? _connectedBranchId;
  int _tabIndex = 0;
  bool _available = true;
  bool _togglingAvailable = false;

  /// Appointment id whose status change is currently in flight (disables the stepper button).
  String? _statusInFlightId;

  /// Appointment ids with an action still waiting in the offline queue.
  Set<String> _pendingApptIds = <String>{};
  OfflineSyncCoordinator? _sync;

  final TextEditingController _aiPromptController = TextEditingController();
  String? _aiAnswer;

  @override
  void initState() {
    super.initState();
    _queueWs.onQueueUpdate = (queue) {
      if (!mounted || _liveShop == null) return;
      HapticFeedback.lightImpact();
      setState(() => _liveShop = _liveShop!.copyWith(queue: queue));
    };
    _queueWs.onConnectionChanged = (connected) {
      if (mounted) setState(() => _wsConnected = connected);
    };
    _sync = context.read<OfflineSyncCoordinator>();
    _sync!.addListener(_refreshPendingIds);
    _loadData();
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) => _loadData(silent: true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.watch<AppBranchState>().selectedBranchId;
    // Only re-open the socket when the branch actually changed; dependency changes fire
    // for every inherited widget update and would otherwise thrash the connection.
    if (_connectedBranchId != branchId) {
      final isSwitch = _connectedBranchId != null;
      _connectedBranchId = branchId;
      _queueWs.disconnect();
      _queueWs.connect(branchId);
      if (isSwitch) _loadData(silent: true);
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _sync?.removeListener(_refreshPendingIds);
    _queueWs.disconnect();
    _aiPromptController.dispose();
    super.dispose();
  }

  Future<void> _refreshPendingIds() async {
    final queue = await OfflineCacheService.readSyncQueue();
    if (!mounted) return;
    final ids = <String>{};
    for (final item in queue) {
      final payload = item['payload'];
      final id = payload is Map ? payload['appointmentId']?.toString() : null;
      if (id != null && id.isNotEmpty) ids.add(id);
    }
    if (ids.length != _pendingApptIds.length || !ids.containsAll(_pendingApptIds)) {
      setState(() => _pendingApptIds = ids);
    }
  }

  Future<void> _loadData({bool silent = false}) async {
    final session = context.read<AuthState>().session;
    if (session == null || !session.isBarber) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Chair workspace is only available for barber accounts.';
      });
      return;
    }

    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final barberId = _barberId ?? await resolveBarberId(session, branchId);

    if (barberId == null) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Your barber profile is not linked to this account yet. Ask an admin to assign it.';
      });
      return;
    }

    _barberId = barberId;

    try {
      if (mounted) {
        final report = await context.read<OfflineSyncCoordinator>().syncNow();
        if (report.didAnything && mounted) {
          final parts = <String>[];
          if (report.synced > 0) parts.add('${report.synced} ${report.synced == 1 ? 'action' : 'actions'} synced');
          if (report.newlyFailed > 0) {
            parts.add('${report.newlyFailed} ${report.newlyFailed == 1 ? 'needs' : 'need'} attention');
          }
          _showSnack(
            parts.join(' · '),
            title: report.newlyFailed > 0 ? 'Sync finished with issues' : 'Back in sync',
            isError: report.newlyFailed > 0 && report.synced == 0,
            icon: Icons.cloud_done_outlined,
          );
        }
      }
      await _refreshPendingIds();
      if (!mounted) return;

      final results = await Future.wait([
        ApiService.getNextAppointment(barberId),
        ApiService.getBarberTodayAppointments(barberId),
        ApiService.getLiveShopStatus(branchId),
        ApiService.getStaffPayout(
          barberId,
          DateTime.now().subtract(const Duration(days: 30)),
          DateTime.now().add(const Duration(days: 1)),
        ),
        ApiService.getMyBarberAvailability(),
      ]);

      if (!mounted) return;

      final today = results[1] as List<AppointmentSummary>;
      await OfflineCacheService.cacheAppointments(today.map((a) => a.toJson()).toList());

      if (!mounted) return;

      final available = results[4] as bool?;
      setState(() {
        _barberId = barberId;
        _nextAppointment = results[0] as AppointmentSummary?;
        _todayAppointments = today;
        _liveShop = results[2] as LiveShopStatus?;
        _payout = results[3] as StaffPayoutReport?;
        if (available != null) _available = available;
        _loading = false;
        _error = _liveShop == null && !silent ? UserMessages.cannotConnect : null;
      });
    } catch (_) {
      if (!mounted) return;
      final cached = await OfflineCacheService.readCachedAppointments();
      final restored = cached.map(AppointmentSummary.fromJson).toList();
      setState(() {
        _loading = false;
        if (restored.isNotEmpty) {
          _todayAppointments = restored;
          AppointmentSummary? next;
          for (final appt in restored) {
            if (!['COMPLETED', 'CANCELLED'].contains(appt.status)) {
              next = appt;
              break;
            }
          }
          _nextAppointment = next;
          _error = "You're offline — showing your saved schedule";
        } else if (!silent) {
          _error = 'Connection error — pull down to retry';
        }
      });
    }
  }

  /// Routes ARRIVED/IN_SERVICE through the timeline endpoints (which stamp arrival/start
  /// timestamps), and falls back to the generic status PATCH for anything else or if the
  /// timeline endpoint isn't available.
  Future<ApiResult<AppointmentSummary>> _requestTransition(String appointmentId, String status) async {
    if (status == 'ARRIVED') {
      final r = await ApiService.markAppointmentArrived(appointmentId);
      if (r.isSuccess || (r.isServerRejection && r.statusCode != 404 && r.statusCode != 405 && r.statusCode != 501)) {
        return r;
      }
    } else if (status == 'IN_SERVICE') {
      final r = await ApiService.startAppointmentService(appointmentId);
      if (r.isSuccess || (r.isServerRejection && r.statusCode != 404 && r.statusCode != 405 && r.statusCode != 501)) {
        return r;
      }
    }
    return ApiService.updateAppointmentStatusResult(appointmentId, status);
  }

  Future<void> _advanceAppointment() async {
    final appt = _nextAppointment;
    if (appt == null) return;

    if (appt.requiresCheckout) {
      await _showCheckoutSheet(appt);
      return;
    }

    final nextStatus = appt.nextStatus;
    if (nextStatus == null) {
      await _loadData();
      return;
    }

    await _setAppointmentStatus(appt, nextStatus, isPrimaryAdvance: true);
  }

  void _showSnack(String message, {required bool isError, String? title, IconData? icon}) {
    showKemekemToast(
      context,
      title: title ?? (isError ? 'Update error' : 'Status updated'),
      message: message,
      isError: isError,
      icon: icon,
    );
  }

  Future<void> _showCheckoutSheet(AppointmentSummary appt) async {
    setState(() => _statusInFlightId = appt.id);
    final outcome = await showAppointmentCheckoutSheet(context, appt, queueOfflineOnFailure: true);
    if (!mounted) return;
    setState(() {
      _statusInFlightId = null;
      if (outcome.didSomething) _nextAppointment = null;
    });
    if (outcome.isCompleted) {
      final r = outcome.result!;
      _showSnack(
        'Complete · ${formatEtb(r.totalEtb)}'
        '${r.barberCommissionEtb > 0 ? ' · you earned ${formatEtb(r.barberCommissionEtb)}' : ''}',
        isError: false,
      );
    } else if (outcome.isQueued) {
      await context.read<OfflineSyncCoordinator>().refreshCounts();
      _showSnack(UserMessages.offlineQueued, isError: false, title: 'Saved offline', icon: Icons.cloud_off_outlined);
    }
    if (outcome.didSomething) _loadData(silent: true);
  }

  Future<void> _setAppointmentStatus(AppointmentSummary appt, String status, {bool isPrimaryAdvance = false}) async {
    if (_statusInFlightId == appt.id || _pendingApptIds.contains(appt.id)) return;
    setState(() => _statusInFlightId = appt.id);

    final result = await _requestTransition(appt.id, status);
    if (!mounted) return;
    setState(() => _statusInFlightId = null);

    if (result.isSuccess && result.data != null) {
      final updated = result.data!;
      _showSnack('✓ ${updated.status.replaceAll('_', ' ').toLowerCase()}', isError: false);
      if (status == 'NO_SHOW' || status == 'CANCELLED' || status == 'COMPLETED') {
        setState(() => _nextAppointment = null);
      } else {
        setState(() => _nextAppointment = updated);
      }
      _loadData(silent: true);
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
      // Optimistically advance so the stepper reflects the queued change instead of looking stuck.
      setState(() {
        _nextAppointment = AppointmentSummary.fromJson({...appt.toJson(), 'status': status});
      });
      _showSnack(UserMessages.offlineQueued, isError: false, title: 'Saved offline', icon: Icons.cloud_off_outlined);
      return;
    }

    _showSnack(
      UserMessages.friendly(result.error, fallback: "Couldn't update this appointment."),
      isError: true,
    );
  }

  Future<void> _confirmAndSetStatus(AppointmentSummary appt, String status) async {
    final label = status == 'NO_SHOW' ? 'Mark as no-show' : 'Cancel appointment';
    final message = status == 'NO_SHOW'
        ? '${appt.customerName} will be marked as a no-show for ${appt.serviceName}${appt.startTime != null ? ' at ${appt.displayTime}' : ''}.'
        : "This cancels ${appt.customerName}'s ${appt.serviceName}${appt.startTime != null ? ' at ${appt.displayTime}' : ''}.";
    final confirmed = await showKConfirmDialog(
      context,
      title: label,
      message: message,
      confirmLabel: status == 'NO_SHOW' ? 'Mark no-show' : 'Cancel appointment',
      destructive: true,
      icon: status == 'NO_SHOW' ? Icons.person_off_outlined : Icons.event_busy_outlined,
    );
    if (!confirmed || !mounted) return;
    await _setAppointmentStatus(appt, status);
  }

  Future<void> _showEarningsDetail() async {
    if (_barberId == null) return;
    final ranges = {
      '7 days': 7,
      '30 days': 30,
      '90 days': 90,
    };
    var selected = '30 days';
    var loadingRange = false;
    StaffPayoutReport? report = _payout;

    await showModalBottomSheet(
      context: context,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Earnings', style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ranges.keys
                    .map(
                      (label) => ChoiceChip(
                        label: Text(label),
                        selected: selected == label,
                        selectedColor: KemekemColors.goldBright,
                        onSelected: loadingRange
                            ? null
                            : (_) async {
                                setModal(() => loadingRange = true);
                                selected = label;
                                final days = ranges[label]!;
                                final next = await ApiService.getStaffPayout(
                                  _barberId!,
                                  DateTime.now().subtract(Duration(days: days)),
                                  DateTime.now().add(const Duration(days: 1)),
                                );
                                setModal(() {
                                  report = next;
                                  loadingRange = false;
                                });
                              },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
              if (loadingRange)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (report == null)
                const Text('No payout data', style: TextStyle(color: Colors.white54))
              else ...[
                Text(formatEtb(report!.calculatedPayout), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Type: ${report!.compensationType}', style: const TextStyle(color: Colors.white70)),
                Text('Revenue generated: ${formatEtb(report!.totalRevenueGenerated)}', style: const TextStyle(color: Colors.white70)),
                Text('Shop share: ${formatEtb(report!.shopNetShare)}', style: const TextStyle(color: Colors.white54)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showNotifications() async {
    final logs = await ApiService.getMyNotifications();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.55,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Notifications', style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 18)),
            ),
            Expanded(
              child: logs.isEmpty
                  ? const KEmptyState(
                      icon: Icons.notifications_none,
                      title: 'No messages',
                      description: 'Queue and booking alerts for you will appear here.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: logs.length,
                      itemBuilder: (_, i) {
                        final log = logs[i];
                        return ListTile(
                          title: Text(log.messageType, style: const TextStyle(color: Colors.white)),
                          subtitle: Text(log.payload, style: const TextStyle(color: Colors.white54), maxLines: 2, overflow: TextOverflow.ellipsis),
                          trailing: Text(log.status, style: TextStyle(color: KemekemColors.goldBright, fontSize: 11)),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAiAssistant() {
    _aiAnswer = null;
    var asking = false;
    final suggestions = [
      'What guard did this client use last time?',
      'Any loyalty or membership notes?',
      'Suggest a style based on their passport',
    ];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: KemekemColors.surfaceElevated,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, color: KemekemColors.goldBright),
                  const SizedBox(width: 8),
                  const Text('AI Barber Assistant', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: suggestions
                    .map(
                      (s) => ActionChip(
                        label: Text(s, style: const TextStyle(fontSize: 11)),
                        onPressed: asking
                            ? null
                            : () async {
                                _aiPromptController.text = s;
                                final phone = _nextAppointment?.customerPhone ?? '';
                                if (phone.isEmpty) {
                                  setModalState(() => _aiAnswer = 'Select a client appointment first.');
                                  return;
                                }
                                setModalState(() => asking = true);
                                final branchId = context.read<AppBranchState>().selectedBranchId;
                                final answer = await ApiService.queryBarberAssistant(s, phone, branchId: branchId);
                                setModalState(() {
                                  asking = false;
                                  _aiAnswer = answer ?? "That didn't work. Please try again.";
                                });
                              },
                      ),
                    )
                    .toList(),
              ),
              if (asking) ...[
                const SizedBox(height: 12),
                const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
              ],
              if (_aiAnswer != null && !asking) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(10)),
                  child: Text(_aiAnswer!, style: TextStyle(color: KemekemColors.goldBright, fontSize: 14)),
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _aiPromptController,
                textInputAction: TextInputAction.send,
                decoration: InputDecoration(
                  hintText: "Ask about this customer's history…",
                  hintStyle: const TextStyle(color: Colors.grey),
                  filled: true,
                  fillColor: Colors.black26,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  suffixIcon: IconButton(
                    tooltip: 'Ask',
                    icon: Icon(Icons.send, color: KemekemColors.goldBright),
                    onPressed: asking
                        ? null
                        : () async {
                            final prompt = _aiPromptController.text.trim();
                            if (prompt.isEmpty) {
                              setModalState(() => _aiAnswer = 'Enter a question first.');
                              return;
                            }
                            final phone = _nextAppointment?.customerPhone ?? '';
                            if (phone.isEmpty) {
                              setModalState(() => _aiAnswer = 'No customer phone on the current appointment.');
                              return;
                            }
                            setModalState(() => asking = true);
                            final branchId = context.read<AppBranchState>().selectedBranchId;
                            final answer = await ApiService.queryBarberAssistant(prompt, phone, branchId: branchId);
                            setModalState(() {
                              asking = false;
                              _aiAnswer = answer ?? "That didn't work. Please try again.";
                            });
                          },
                  ),
                ),
                onSubmitted: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleAvailable(bool value) async {
    setState(() => _togglingAvailable = true);
    final result = await ApiService.setMyBarberAvailability(value);
    if (!mounted) return;
    setState(() => _togglingAvailable = false);
    if (result.isSuccess) {
      setState(() => _available = value);
      _showSnack(value ? 'Now accepting bookings' : 'Hidden from booking', isError: false);
    } else {
      _showSnack(UserMessages.friendly(result.error, fallback: 'Could not update availability'), isError: true);
    }
  }

  Future<void> _openQuickSale() async {
    if (_barberId == null) return;
    final appt = _nextAppointment;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => BarberQuickSaleSheet(
        barberId: _barberId!,
        preferredCustomerId: appt?.customerId.isNotEmpty == true ? appt!.customerId : null,
        preferredCustomerName: appt?.customerName,
        preferredCustomerPhone: appt?.customerPhone,
      ),
    );
    if (ok == true) _loadData(silent: true);
  }

  int get _completedToday => _todayAppointments.where((a) => a.status == 'COMPLETED').length;
  int get _remainingToday => _todayAppointments.where((a) => !['COMPLETED', 'CANCELLED', 'NO_SHOW'].contains(a.status)).length;
  double get _myRevenueToday => _todayAppointments
      .where((a) => a.status == 'COMPLETED')
      .fold(0.0, (sum, a) => sum + a.servicePriceEtb);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final email = auth.session?.email ?? '';
    final name = displayNameFromEmail(email);
    final appt = _nextAppointment;

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      floatingActionButton: _tabIndex == 0 && _barberId != null
          ? FloatingActionButton.extended(
              onPressed: _openQuickSale,
              backgroundColor: KemekemColors.goldBright,
              foregroundColor: Colors.black,
              icon: const Icon(Icons.point_of_sale_rounded),
              label: const Text('Quick sale'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        backgroundColor: KemekemColors.surfaceElevated,
        indicatorColor: KemekemColors.goldBright.withValues(alpha: 0.2),
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.content_cut_rounded), label: 'Chair'),
          NavigationDestination(icon: Icon(Icons.today_rounded), label: 'Day'),
          NavigationDestination(icon: Icon(Icons.verified_user_outlined), label: 'Verify'),
          NavigationDestination(icon: Icon(Icons.person_outline_rounded), label: 'Me'),
        ],
      ),
      body: SafeArea(
        child: _loading && appt == null && _todayAppointments.isEmpty
            ? Center(child: CircularProgressIndicator(color: KemekemColors.goldBright))
            : Column(
                children: [
                  _buildHeader(name),
                  if (_tabIndex == 0 || _tabIndex == 1) const OfflineSyncBanner(),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: KCard(
                        color: Colors.red.shade900.withValues(alpha: 0.2),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            const Icon(Icons.wifi_off_rounded, color: Colors.redAccent, size: 20),
                            const SizedBox(width: 12),
                            Expanded(child: Text(_error!, style: const TextStyle(fontSize: 13))),
                            TextButton(onPressed: _loadData, child: const Text('Retry')),
                          ],
                        ),
                      ),
                    ),
                  Expanded(
                    child: IndexedStack(
                      index: _tabIndex,
                      children: [
                        _buildChairTab(appt),
                        _buildDayTab(appt),
                        const AdminVerifierTab(),
                        _buildMeTab(),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildHeader(String name) {
    return KHeroBackground(
      height: 108,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${barberGreeting()},', style: kemekemLabel(color: KemekemColors.goldBright)),
                  Text(name, style: kemekemDisplay(context, size: 26), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _available ? KemekemColors.success : Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _available ? 'Available' : 'Unavailable',
                        style: TextStyle(
                          color: _available ? KemekemColors.success : Colors.orange,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          '· ${_liveShop?.branchName ?? 'Your chair'}',
                          style: TextStyle(color: KemekemColors.textMuted, fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Semantics(
              label: _available ? 'Available for bookings' : 'Unavailable for bookings',
              child: Switch(
                value: _available,
                activeThumbColor: KemekemColors.goldBright,
                onChanged: _togglingAvailable ? null : _toggleAvailable,
              ),
            ),
            IconButton(
              tooltip: 'Refresh',
              icon: Icon(Icons.refresh_rounded, color: KemekemColors.textSecondary),
              onPressed: () => _loadData(),
            ),
            PopupMenuButton<_HeaderAction>(
              tooltip: 'More',
              icon: Icon(Icons.more_vert_rounded, color: KemekemColors.textSecondary),
              onSelected: (action) {
                switch (action) {
                  case _HeaderAction.verify:
                    setState(() => _tabIndex = 2);
                    break;
                  case _HeaderAction.notifications:
                    _showNotifications();
                    break;
                  case _HeaderAction.assistant:
                    _showAiAssistant();
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: _HeaderAction.verify,
                  child: ListTile(
                    leading: Icon(Icons.verified_user_outlined),
                    title: Text('Verify payments'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: _HeaderAction.notifications,
                  child: ListTile(
                    leading: Icon(Icons.notifications_outlined),
                    title: Text('Notifications'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: _HeaderAction.assistant,
                  child: ListTile(
                    leading: Icon(Icons.auto_awesome_rounded),
                    title: Text('AI assistant'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChairTab(AppointmentSummary? appt) {
    return RefreshIndicator(
      onRefresh: _loadData,
      color: KemekemColors.goldBright,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
        children: [
          KBentoTile(
            gradient: appt != null ? KemekemGradients.avatar(appt.customerName) : null,
            color: appt == null ? KemekemColors.surfaceElevated : null,
            padding: const EdgeInsets.all(22),
            child: appt == null ? _buildEmptyState() : _buildNextAppointment(appt),
          ),
          if (appt != null && appt.customerId.isNotEmpty) ...[
            const SizedBox(height: 12),
            KCard(
              padding: const EdgeInsets.all(16),
              child: CustomerHistoryPanel(
                customerId: appt.customerId,
                customerLabel: appt.customerName,
                barberId: _barberId,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDayTab(AppointmentSummary? appt) {
    final queueCount = _liveShop?.waitingCount ?? 0;
    return RefreshIndicator(
      onRefresh: _loadData,
      color: KemekemColors.goldBright,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: KBentoTile(
                    light: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('MY DAY', style: kemekemLabel(color: Colors.black45)),
                        Text('$_completedToday', style: kemekemDisplay(context, size: 28, color: Colors.black)),
                        Text('$_remainingToday left · ${formatEtb(_myRevenueToday)}', style: const TextStyle(color: Colors.black54, fontSize: 11)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: KBentoTile(
                    gradient: const LinearGradient(colors: [Color(0xFF1A2A1F), Color(0xFF0A0F0A)]),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('SHOP', style: kemekemLabel(color: KemekemColors.goldBright)),
                        Text(
                          _liveShop != null ? '${_liveShop!.activeChairs}/${_liveShop!.totalChairs}' : '—',
                          style: kemekemDisplay(context, size: 28),
                        ),
                        Text(
                          queueCount > 0 ? '$queueCount in queue' : 'Queue clear',
                          style: TextStyle(color: KemekemColors.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TodaySchedulePanel(
            appointments: _todayAppointments,
            currentAppointmentId: appt?.id,
            expanded: _scheduleExpanded,
            onToggle: () => setState(() => _scheduleExpanded = !_scheduleExpanded),
            onSelect: (selected) {
              if (selected.status == 'COMPLETED' || selected.status == 'CANCELLED') return;
              setState(() {
                _nextAppointment = selected;
                _tabIndex = 0;
              });
            },
          ),
          if (_todayAppointments.isEmpty) ...[
            const SizedBox(height: 12),
            const KEmptyState(
              icon: Icons.event_available_outlined,
              title: 'No appointments today',
              description: 'Walk-ins from the queue will show up here once claimed.',
            ),
          ],
          if (_liveShop != null) ...[
            const SizedBox(height: 12),
            KCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('WALK-IN QUEUE', style: kemekemLabel()),
                      const Spacer(),
                      Icon(Icons.circle, size: 8, color: _wsConnected ? KemekemColors.success : Colors.orange),
                      const SizedBox(width: 6),
                      Text(_wsConnected ? 'Live' : 'Polling', style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  BarberQueuePanel(
                    queue: _liveShop!.queue,
                    onAdvance: (_) => _loadData(silent: true),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMeTab() {
    return RefreshIndicator(
      onRefresh: _loadData,
      color: KemekemColors.goldBright,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          if (_payout != null) ...[
            InkWell(
              onTap: _showEarningsDetail,
              borderRadius: BorderRadius.circular(16),
              child: KBentoTile(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: KemekemColors.goldBright.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(Icons.payments_rounded, color: KemekemColors.goldBright),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('EARNINGS · 30D', style: kemekemLabel(color: KemekemColors.goldBright)),
                          Text(formatEtb(_payout!.calculatedPayout), style: kemekemDisplay(context, size: 22)),
                          Text(
                            '${_payout!.compensationType} · ${formatEtb(_payout!.totalRevenueGenerated)} revenue · tap for details',
                            style: TextStyle(color: KemekemColors.textMuted, fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: KemekemColors.textMuted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          const BarberAvailabilityPanel(),
          const SizedBox(height: 12),
          const KCard(
            padding: EdgeInsets.all(16),
            child: BarberPortfolioPanel(),
          ),
          if (_barberId != null) ...[
            const SizedBox(height: 12),
            BarberReviewsPanel(barberId: _barberId!),
          ],
          const SizedBox(height: 12),
          KBentoTile(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountSettingsScreen())),
            padding: const EdgeInsets.all(16),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.settings_outlined, color: KemekemColors.goldBright),
              title: const Text('Account & settings'),
              subtitle: const Text('Language, sessions, sign out'),
              trailing: Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Column(
      children: [
        Text('ALL CLEAR', style: kemekemLabel(color: KemekemColors.goldBright)),
        const SizedBox(height: 20),
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: KemekemColors.surfaceElevated,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: KemekemColors.border),
          ),
          child: Icon(Icons.local_cafe_outlined, color: KemekemColors.goldBright, size: 32),
        ),
        const SizedBox(height: 16),
        Text('No more clients today', style: kemekemDisplay(context, size: 22)),
        const SizedBox(height: 6),
        Text('Enjoy the break — or run a quick sale for a walk-in',
            style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13), textAlign: TextAlign.center),
      ],
    );
  }

  Widget _buildNextAppointment(AppointmentSummary appt) {
    final isBusy = _statusInFlightId == appt.id || _pendingApptIds.contains(appt.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('UP NEXT', style: kemekemLabel(color: KemekemColors.goldBright)),
            const Spacer(),
            if (appt.startTime != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: KemekemColors.goldBright.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(KemekemRadii.pill),
                ),
                child: Text(appt.displayTime, style: TextStyle(color: KemekemColors.goldBright, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(appt.customerName, style: kemekemDisplay(context, size: 26), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 6),
        Text(
          '${appt.serviceName} · ${formatEtb(appt.servicePriceEtb)} · ${appt.durationMinutes} min',
          style: TextStyle(color: KemekemColors.textSecondary, fontSize: 15),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (appt.notes != null && appt.notes!.isNotEmpty) ...[
          const SizedBox(height: 14),
          Semantics(
            button: true,
            label: 'Notes: ${appt.notes}. Open AI assistant',
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                onTap: _showAiAssistant,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: KemekemColors.bg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: KemekemColors.border),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.notes_rounded, color: KemekemColors.goldBright, size: 18),
                      const SizedBox(width: 10),
                      Expanded(child: Text(appt.notes!, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13), maxLines: 3, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        BarberStepper(status: appt.status),
        if (appt.nextStatus != null || appt.requiresCheckout) ...[
          const SizedBox(height: 16),
          KPrimaryButton(
            label: isBusy ? 'Queued — will sync' : (appt.requiresCheckout ? 'Checkout & complete' : appt.nextActionLabel),
            onPressed: (_loading || isBusy) ? null : _advanceAppointment,
            loading: _statusInFlightId == appt.id,
          ),
        ],
        if (appt.status == 'BOOKED' ||
            appt.status == 'PENDING_PAYMENT' ||
            appt.status == 'ARRIVED') ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: KemekemColors.goldBright,
                    side: BorderSide(color: KemekemColors.goldBright),
                  ),
                  onPressed: () => setState(() => _tabIndex = 2),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Verify payment'),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<_AppointmentAction>(
                tooltip: 'More actions',
                enabled: !isBusy,
                onSelected: (action) {
                  switch (action) {
                    case _AppointmentAction.noShow:
                      _confirmAndSetStatus(appt, 'NO_SHOW');
                      break;
                    case _AppointmentAction.cancel:
                      _confirmAndSetStatus(appt, 'CANCELLED');
                      break;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: _AppointmentAction.noShow,
                    child: ListTile(
                      leading: Icon(Icons.person_off_outlined, color: Colors.redAccent),
                      title: Text('No-show'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuItem(
                    value: _AppointmentAction.cancel,
                    child: ListTile(
                      leading: Icon(Icons.event_busy_outlined, color: Colors.redAccent),
                      title: Text('Cancel'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: KemekemColors.border),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.more_horiz, color: KemekemColors.textSecondary),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

enum _HeaderAction { verify, notifications, assistant }

enum _AppointmentAction { noShow, cancel }
