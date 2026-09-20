import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/offline_cache_service.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/services/queue_websocket_service.dart';
import '../../core/services/session_helpers.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/appointment_checkout_sheet.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/k_widgets.dart';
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
  int _tabIndex = 0;
  bool _available = true;
  bool _togglingAvailable = false;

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
    _loadData();
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) => _loadData(silent: true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.read<AppBranchState>().selectedBranchId;
    _queueWs.disconnect();
    _queueWs.connect(branchId);
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _queueWs.disconnect();
    _aiPromptController.dispose();
    super.dispose();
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
        _error = 'Barber profile not linked to ${session.email}. Ask an admin to assign your barber ID.';
      });
      return;
    }

    _barberId = barberId;

    try {
      final synced = await OfflineSyncService.replayPendingActions();
      if (synced > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Synced $synced offline action(s)'), behavior: SnackBarBehavior.floating),
        );
      }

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
        _error = _liveShop == null && !silent ? 'Cannot reach backend. Run: make up && make boot-backend' : null;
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
          _error = 'Offline mode — showing cached schedule';
        } else if (!silent) {
          _error = 'Connection error — pull down to retry';
        }
      });
    }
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

    setState(() => _loading = true);

    final updated = await ApiService.updateAppointmentStatus(appt.id, nextStatus);
    if (!mounted) return;

    if (updated == null) {
      await OfflineCacheService.enqueueSync({
        'type': 'update_status',
        'appointmentId': appt.id,
        'status': nextStatus,
      });
      setState(() => _loading = false);
      _showSnack('Offline — status queued for sync');
      return;
    }

    setState(() {
      _nextAppointment = updated;
      _loading = false;
    });
    _showSnack('✓ ${updated.status.replaceAll('_', ' ').toLowerCase()}');
    _loadData(silent: true);
  }

  void _showSnack(String message) {
    final isErr = message.toLowerCase().contains('failed') || message.toLowerCase().contains('error');
    showKemekemToast(
      context,
      title: isErr ? 'Update Error' : 'Status Updated',
      message: message,
      isError: isErr,
    );
  }


  Future<void> _showCheckoutSheet(AppointmentSummary appt) async {
    setState(() => _loading = true);
    final ok = await showAppointmentCheckoutSheet(context, appt, queueOfflineOnFailure: true);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (ok) _nextAppointment = null;
    });
    if (ok) _loadData(silent: true);
  }

  Future<void> _setAppointmentStatus(AppointmentSummary appt, String status) async {
    final updated = await ApiService.updateAppointmentStatus(appt.id, status);
    if (!mounted) return;
    if (updated == null) {
      await OfflineCacheService.enqueueSync({
        'type': 'update_status',
        'appointmentId': appt.id,
        'status': status,
      });
      _showSnack('Offline — $status queued');
      return;
    }
    _showSnack(status == 'NO_SHOW' ? 'Marked no-show' : status == 'CANCELLED' ? 'Cancelled' : 'Updated');
    if (status == 'NO_SHOW' || status == 'CANCELLED' || status == 'COMPLETED') {
      setState(() => _nextAppointment = null);
    } else {
      setState(() => _nextAppointment = updated);
    }
    _loadData(silent: true);
  }

  Future<void> _showEarningsDetail() async {
    if (_barberId == null) return;
    final ranges = {
      '7 days': 7,
      '30 days': 30,
      '90 days': 90,
    };
    var selected = '30 days';
    StaffPayoutReport? report = _payout;

    await showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Earnings', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ranges.keys
                    .map(
                      (label) => ChoiceChip(
                        label: Text(label),
                        selected: selected == label,
                        selectedColor: Colors.amber,
                        onSelected: (_) async {
                          selected = label;
                          final days = ranges[label]!;
                          final next = await ApiService.getStaffPayout(
                            _barberId!,
                            DateTime.now().subtract(Duration(days: days)),
                            DateTime.now().add(const Duration(days: 1)),
                          );
                          setModal(() => report = next);
                        },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 16),
              if (report == null)
                const Text('No payout data', style: TextStyle(color: Colors.white54))
              else ...[
                Text('${report!.calculatedPayout.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Type: ${report!.compensationType}', style: const TextStyle(color: Colors.white70)),
                Text('Revenue generated: ${report!.totalRevenueGenerated.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.white70)),
                Text('Shop share: ${report!.shopNetShare.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.white54)),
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
      backgroundColor: const Color(0xFF1A1A1D),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.55,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text('Notifications', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 18)),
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
                          subtitle: Text(log.payload, style: const TextStyle(color: Colors.white54), maxLines: 2),
                          trailing: Text(log.status, style: const TextStyle(color: Colors.amber, fontSize: 11)),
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
    final suggestions = [
      'What guard did this client use last time?',
      'Any loyalty or membership notes?',
      'Suggest a style based on their passport',
    ];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: const Color(0xFF1A1A1D),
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
              const Row(
                children: [
                  Icon(Icons.auto_awesome, color: Colors.amber),
                  SizedBox(width: 8),
                  Text('AI Barber Assistant', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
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
                        onPressed: () async {
                          _aiPromptController.text = s;
                          final phone = _nextAppointment?.customerPhone ?? '';
                          if (phone.isEmpty) {
                            setModalState(() => _aiAnswer = 'Select a client appointment first.');
                            return;
                          }
                          final branchId = context.read<AppBranchState>().selectedBranchId;
                          final answer = await ApiService.queryBarberAssistant(s, phone, branchId: branchId);
                          setModalState(() => _aiAnswer = answer ?? 'No response from AI assistant.');
                        },
                      ),
                    )
                    .toList(),
              ),
              if (_aiAnswer != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(10)),
                  child: Text(_aiAnswer!, style: const TextStyle(color: Colors.amber, fontSize: 14)),
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _aiPromptController,
                decoration: InputDecoration(
                  hintText: 'Ask about this customer\'s history…',
                  hintStyle: const TextStyle(color: Colors.grey),
                  filled: true,
                  fillColor: Colors.black26,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.send, color: Colors.amber),
                    onPressed: () async {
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
                      final branchId = context.read<AppBranchState>().selectedBranchId;
                      final answer = await ApiService.queryBarberAssistant(prompt, phone, branchId: branchId);
                      setModalState(() => _aiAnswer = answer ?? 'No response from AI assistant.');
                    },
                  ),
                ),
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
      _showSnack(value ? 'Now accepting bookings' : 'Hidden from booking');
    } else {
      _showSnack(result.error ?? 'Could not update availability');
    }
  }

  Future<void> _openQuickSale() async {
    if (_barberId == null) return;
    final appt = _nextAppointment;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1A1A1D),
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
            ? const Center(child: CircularProgressIndicator(color: KemekemColors.goldBright))
            : Column(
                children: [
                  _buildHeader(name),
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
                  Text(name, style: kemekemDisplay(context, size: 26)),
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
                      Text('· ${_liveShop?.branchName ?? 'Your chair'}', style: const TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            Switch(
              value: _available,
              activeThumbColor: KemekemColors.goldBright,
              onChanged: _togglingAvailable ? null : _toggleAvailable,
            ),
            IconButton(
              icon: const Icon(Icons.verified_user_outlined, color: KemekemColors.goldBright),
              tooltip: 'Verify payments',
              onPressed: () => setState(() => _tabIndex = 2),
            ),
            IconButton(icon: const Icon(Icons.notifications_outlined, color: KemekemColors.textSecondary), tooltip: 'Notifications', onPressed: _showNotifications),
            IconButton(icon: const Icon(Icons.auto_awesome_rounded, color: KemekemColors.goldBright), tooltip: 'AI Assistant', onPressed: _showAiAssistant),
            IconButton(icon: const Icon(Icons.refresh_rounded, color: KemekemColors.textSecondary), onPressed: () => _loadData()),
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
                        Text('$_remainingToday left · ${_myRevenueToday.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.black54, fontSize: 11)),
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
                          style: const TextStyle(color: KemekemColors.textMuted, fontSize: 11),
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
                      Text(_wsConnected ? 'Live' : 'Polling', style: const TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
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
                      child: const Icon(Icons.payments_rounded, color: KemekemColors.goldBright),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('EARNINGS · 30D', style: kemekemLabel(color: KemekemColors.goldBright)),
                          Text('${_payout!.calculatedPayout.toStringAsFixed(0)} ETB', style: kemekemDisplay(context, size: 22)),
                          Text(
                            '${_payout!.compensationType} · ${_payout!.totalRevenueGenerated.toStringAsFixed(0)} ETB revenue · tap for details',
                            style: const TextStyle(color: KemekemColors.textMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: KemekemColors.textMuted),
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
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.settings_outlined, color: KemekemColors.goldBright),
              title: Text('Account & settings'),
              subtitle: Text('Language, sessions, sign out'),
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
          child: const Icon(Icons.local_cafe_outlined, color: KemekemColors.goldBright, size: 32),
        ),
        const SizedBox(height: 16),
        Text('No more clients today', style: kemekemDisplay(context, size: 22)),
        const SizedBox(height: 6),
        const Text('Enjoy the break — or run a quick sale for a walk-in', style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
      ],
    );
  }

  Widget _buildNextAppointment(AppointmentSummary appt) {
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
                child: Text(appt.displayTime, style: const TextStyle(color: KemekemColors.goldBright, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(appt.customerName, style: kemekemDisplay(context, size: 26)),
        const SizedBox(height: 6),
        Text(
          '${appt.serviceName} · ${appt.servicePriceEtb.toStringAsFixed(0)} ETB · ${appt.durationMinutes} min',
          style: const TextStyle(color: KemekemColors.textSecondary, fontSize: 15),
        ),
        if (appt.notes != null && appt.notes!.isNotEmpty) ...[
          const SizedBox(height: 14),
          GestureDetector(
            onTap: _showAiAssistant,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: KemekemColors.bg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: KemekemColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.notes_rounded, color: KemekemColors.goldBright, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: Text(appt.notes!, style: const TextStyle(color: KemekemColors.textSecondary, fontSize: 13))),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        BarberStepper(status: appt.status),
        if (appt.nextStatus != null || appt.requiresCheckout) ...[
          const SizedBox(height: 16),
          KPrimaryButton(
            label: appt.requiresCheckout ? 'Checkout & complete' : appt.nextActionLabel,
            onPressed: _loading ? null : _advanceAppointment,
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
                    side: const BorderSide(color: KemekemColors.goldBright),
                  ),
                  onPressed: () => setState(() => _tabIndex = 2),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Verify payment'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _loading ? null : () => _setAppointmentStatus(appt, 'NO_SHOW'),
                child: const Text('No-show'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _loading ? null : () => _setAppointmentStatus(appt, 'CANCELLED'),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ],

      ],
    );
  }
}
