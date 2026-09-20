import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/models/auth_session.dart';
import '../../core/models/booking_prefill.dart';
import '../../core/models/models.dart';
import '../../core/services/api/customer_api.dart';
import '../../core/services/api_result.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/app_locale_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/customer_guard.dart';
import '../../core/services/customer_profile_state.dart';
import '../../core/services/deep_link_service.dart';
import '../../core/services/deposit_payment_service.dart';
import '../../core/services/queue_helpers.dart';
import '../../core/services/queue_websocket_service.dart';
import '../../core/services/session_helpers.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/a11y.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_confirm_dialog.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';
import '../../l10n/app_localizations.dart';
import 'booking_flow_screen.dart';
import 'branch_reviews_screen.dart';
import 'customer_appointments_screen.dart';
import 'customer_notifications_sheet.dart';
import 'customer_payments_screen.dart';
import 'customer_profile_screen.dart';
import 'deposit_checkout_dialog.dart';
import 'discovery_hub_screen.dart';
import 'haircut_passport_sheet.dart';
import 'manual_payment_sheet.dart';
import 'review_sheet.dart';
import 'widgets/customer_appointment_row.dart';
import 'widgets/your_turn_dialog.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  LiveShopStatus? _liveShop;
  QueueItem? _myQueueItem;
  LoyaltySummary? _loyalty;
  List<LoyaltySummary> _loyaltyAccounts = [];
  CustomerMembershipSummary? _membership;
  List<AppointmentSummary> _reviewableAppointments = [];
  List<DiscoveryBranch> _discoveryBranches = [];
  DiscoveryBranch? _qrBranch;
  List<WaitlistOffer> _waitlistOffers = [];
  List<AppointmentSummary> _upcomingAppointments = [];
  List<ManualPaymentSubmission> _recentPayments = [];
  double? _rebookBarberRating;
  HaircutHistoryItem? _lastCut;
  bool _loading = true;
  String? _error;
  bool _wsConnected = false;
  Timer? _refreshTimer;
  final QueueWebSocketService _queueWs = QueueWebSocketService();
  String? _connectedBranchId;
  int _loadRequestId = 0;

  /// `<queueItemId>:<POS1|NOTIFIED>` of the last "your turn" alert so each transition fires once.
  String? _turnAlertKey;
  bool _turnDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _queueWs.onQueueUpdate = _applyQueueUpdate;
    _queueWs.onConnectionChanged = (connected) {
      if (mounted) setState(() => _wsConnected = connected);
    };
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) => _loadData(silent: true));
    DeepLinkService.setCustomerShellReady(true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumePendingBooking());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchState = context.watch<AppBranchState>();
    final branchId = branchState.hasBranch ? branchState.selectedBranchId : null;
    if (_connectedBranchId != branchId) {
      _connectedBranchId = branchId;
      _queueWs.disconnect();
      if (branchId != null) {
        _queueWs.connect(branchId);
        _loadData();
      }
    }
  }

  @override
  void dispose() {
    DeepLinkService.setCustomerShellReady(false);
    _refreshTimer?.cancel();
    _queueWs.disconnect();
    super.dispose();
  }

  void _consumePendingBooking() {
    final prefill = DeepLinkService.takePendingBooking();
    if (prefill == null || !mounted) return;
    _openBooking(prefill: prefill);
  }

  // ---------------------------------------------------------------------------
  // Queue

  QueueItem? _resolveQueueItem(List<QueueItem> queue, String phone, QueueItem? previous) {
    if (previous != null) {
      for (final item in queue) {
        if (item.id == previous.id && isActiveQueueStatus(item.status)) {
          return item;
        }
      }
    }
    return findActiveQueueItem(queue, phone);
  }

  List<QueueItem> _waitingQueue([List<QueueItem>? queue]) =>
      (queue ?? _liveShop?.queue ?? const []).where((q) => q.status == 'WAITING' || q.status == 'NOTIFIED').toList();

  int? _myQueuePosition() {
    if (_myQueueItem == null || _liveShop == null) return null;
    final idx = _waitingQueue().indexWhere((q) => q.id == _myQueueItem!.id);
    return idx >= 0 ? idx + 1 : null;
  }

  void _applyQueueUpdate(List<QueueItem> queue) {
    if (!mounted || _liveShop == null) return;

    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final phone = customerPhone(session, profileState);
    final myItem = _resolveQueueItem(queue, phone, _myQueueItem);

    setState(() {
      _liveShop = _liveShop!.copyWith(queue: queue);
      _myQueueItem = myItem;
    });
    _maybeAlertYourTurn();
  }

  /// Fires the "your turn" alert once when the customer is called (NOTIFIED) or reaches #1.
  void _maybeAlertYourTurn() {
    final item = _myQueueItem;
    if (item == null) {
      _turnAlertKey = null;
      return;
    }
    final position = _myQueuePosition();
    final String? key;
    if (item.status == 'NOTIFIED') {
      key = '${item.id}:NOTIFIED';
    } else if (position == 1) {
      key = '${item.id}:POS1';
    } else {
      key = null;
    }
    if (key == null) {
      // Back in the line (e.g. someone with priority joined) — allow a fresh alert later.
      if (_turnAlertKey?.endsWith(':POS1') ?? false) _turnAlertKey = null;
      return;
    }
    if (_turnAlertKey == key || _turnDialogOpen) return;
    _turnAlertKey = key;
    _turnDialogOpen = true;
    showYourTurnDialog(context, queueNumber: item.queueNumber, branchName: _liveShop?.branchName)
        .whenComplete(() => _turnDialogOpen = false);
  }

  Future<void> _joinQueue() async {
    if (!requireCustomerPhone(context, action: 'join the queue')) return;

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final phone = customerPhone(session, profileState);

    final existing = findActiveQueueItem(_liveShop?.queue ?? [], phone);
    if (existing != null) {
      setState(() => _myQueueItem = existing);
      showKemekemToast(
        context,
        title: 'Already in queue',
        message: 'You are currently in the live queue as #${existing.queueNumber}.',
      );
      return;
    }

    final result = await ApiService.joinQueue(branchId, customerDisplayName(session, profileState), phone);
    if (!mounted) return;

    if (!result.isSuccess || result.data == null) {
      showKemekemToast(
        context,
        title: 'Queue unavailable',
        message: result.isNetworkError ? UserMessages.cannotConnect : UserMessages.friendly(result.error),
        isError: true,
      );
      return;
    }

    final item = result.data!;
    setState(() => _myQueueItem = item);
    showKemekemToast(
      context,
      title: 'Queue confirmed',
      message: 'Joined live queue as #${item.queueNumber} • Est. wait: ${item.estimatedWaitMinutes} min',
    );
    _loadData(silent: true);
  }

  Future<void> _confirmLeaveQueue() async {
    final item = _myQueueItem;
    if (item == null) return;
    final confirmed = await showKConfirmDialog(
      context,
      title: 'Leave the queue?',
      message: "You'll lose your place (#${item.queueNumber}). You can join again later, but you'll start at the back.",
      confirmLabel: 'Leave queue',
      cancelLabel: 'Stay',
      destructive: true,
      icon: Icons.exit_to_app_rounded,
    );
    if (confirmed && mounted) await _leaveQueue();
  }

  Future<void> _leaveQueue() async {
    if (_myQueueItem == null) return;

    final result = await ApiService.leaveQueue(_myQueueItem!.id);
    if (!mounted) return;

    if (result.isSuccess) {
      setState(() {
        _myQueueItem = null;
        _turnAlertKey = null;
      });
      showKemekemToast(context, title: 'Left queue', message: 'You have been removed from the walk-in queue.');
      _loadData(silent: true);
    } else {
      showKemekemToast(
        context,
        title: "Couldn't leave the queue",
        message: result.isNetworkError ? UserMessages.cannotConnect : UserMessages.friendly(result.error),
        isError: true,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Loading

  /// Device position when location permission was already granted; null otherwise
  /// (we never prompt from the home screen — the map does that).
  static Future<({double lat, double lng})?> _deviceLocation() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) return null;
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 6));
      return (lat: pos.latitude, lng: pos.longitude);
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadData({bool silent = false}) async {
    final branchState = context.read<AppBranchState>();
    if (!branchState.hasBranch) {
      if (_loading) setState(() => _loading = false);
      return;
    }
    final branchId = branchState.selectedBranchId;
    final requestId = ++_loadRequestId;

    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final profileState = context.read<CustomerProfileState>();
    final session = context.read<AuthState>().session;
    final customerId = session?.customerId;
    if (customerId != null && customerId.isNotEmpty) {
      await profileState.loadForSession(session);
    }

    final results = await Future.wait<dynamic>([
      ApiService.getLiveShopStatus(branchId),
      ApiService.getMyLoyalty(),
      ApiService.getMyMembership(),
      ApiService.getReviewableAppointments(),
      ApiService.getBranchQr(branchId),
      ApiService.getWaitlistOffers(),
      ApiService.getUpcomingAppointments(),
      ApiService.getMyPayments(),
      _deviceLocation(),
      if (customerId != null && customerId.isNotEmpty) CustomerApi.getLastCut(customerId) else Future.value(null),
    ]);
    if (!mounted || requestId != _loadRequestId) return;

    final liveShop = results[0] as LiveShopStatus?;
    final loyaltyList = results[1] as List<LoyaltySummary>;
    final membership = results[2] as CustomerMembershipSummary?;
    final reviewable = results[3] as List<AppointmentSummary>;
    final qrBranch = results[4] as DiscoveryBranch?;
    final waitlistOffers = results[5] as List<WaitlistOffer>;
    final upcoming = results[6] as List<AppointmentSummary>;
    final payments = results[7] as ApiResult<List<ManualPaymentSubmission>>;
    final device = results[8] as ({double lat, double lng})?;
    final lastCut = results[9] as HaircutHistoryItem?;

    if (liveShop == null) {
      if (silent && _liveShop != null) {
        // Background refresh failed — keep showing the last good data.
        return;
      }
      setState(() {
        _loading = false;
        _error = UserMessages.cannotConnect;
      });
      return;
    }

    final phone = customerPhone(session, profileState);
    final myItem = _resolveQueueItem(liveShop.queue, phone, _myQueueItem);

    setState(() {
      _liveShop = liveShop;
      _myQueueItem = myItem;
      _loyaltyAccounts = loyaltyList;
      _loyalty =
          loyaltyList.isNotEmpty ? loyaltyList.reduce((a, b) => a.pointsBalance >= b.pointsBalance ? a : b) : null;
      _membership = membership;
      _reviewableAppointments = reviewable;
      _qrBranch = qrBranch;
      _waitlistOffers = waitlistOffers.where((o) => o.status == 'OFFERED').toList();
      _upcomingAppointments = upcoming;
      if (payments.isSuccess) _recentPayments = payments.data ?? const [];
      _lastCut = lastCut;
      _loading = false;
      _error = null;
    });
    _maybeAlertYourTurn();

    // Secondary data: nearby shops (device location, else branch coordinates) and the
    // rebook barber rating. Each patches its own field so the first paint is not delayed.
    final lat = device?.lat ?? qrBranch?.latitude ?? 9.0100;
    final lng = device?.lng ?? qrBranch?.longitude ?? 38.7600;
    ApiService.getDiscoveryBranches(lat: lat, lng: lng).then((discovery) {
      if (!mounted || requestId != _loadRequestId) return;
      setState(() => _discoveryBranches = discovery);
    });

    final rebookSource = reviewable.isNotEmpty ? reviewable.first : (upcoming.isNotEmpty ? upcoming.first : null);
    final rebookBarberId = rebookSource?.barberId ?? lastCut?.barberId;
    if (rebookBarberId != null && rebookBarberId.isNotEmpty) {
      ApiService.getBookingCatalog(branchId).then((catalog) {
        if (!mounted || requestId != _loadRequestId || catalog == null) return;
        for (final barber in catalog.barbers) {
          if (barber.id == rebookBarberId) {
            setState(() => _rebookBarberRating = barber.rating);
            return;
          }
        }
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Waitlist / membership / reviews

  Future<void> _acceptWaitlistOffer(WaitlistOffer offer) async {
    setState(() => _loading = true);
    var confirmation = await ApiService.acceptWaitlistOffer(offer.waitlistEntryId);
    if (!mounted) return;

    if (confirmation == null) {
      setState(() => _loading = false);
      showKemekemToast(
        context,
        title: 'Offer unavailable',
        message: "Couldn't accept this waitlist offer. It may have expired.",
        isError: true,
      );
      return;
    }
    setState(() => _loading = false);

    if (confirmation.needsDepositPayment) {
      final session = context.read<AuthState>().session;
      final result = await runDepositCheckout(
        context,
        appointmentId: confirmation.appointmentId,
        customerEmail: session?.email ?? '',
      );
      if (!mounted) return;
      if (result?.status != null) confirmation = result!.status!;
    }

    final locale = Localizations.localeOf(context).toString();
    final settled = confirmation.depositPaid || !confirmation.needsDepositPayment;
    showKemekemToast(
      context,
      title: settled ? 'Booked' : 'Slot reserved',
      message: settled
          ? '${confirmation.serviceName} · ${DateFormat('EEE HH:mm', locale).format(confirmation.startTime)}'
          : 'Complete the deposit from your bookings to confirm.',
    );
    _loadData(silent: true);
  }

  Future<void> _declineWaitlistOffer(WaitlistOffer offer) async {
    final ok = await ApiService.declineWaitlistOffer(offer.waitlistEntryId);
    if (!mounted) return;
    if (ok) {
      setState(() => _waitlistOffers.removeWhere((o) => o.waitlistEntryId == offer.waitlistEntryId));
      showKemekemToast(context, message: 'Offer declined');
    } else {
      showKemekemToast(context, message: UserMessages.genericFailure, isError: true);
    }
  }

  Future<void> _renewMembership() async {
    final renewed = await ApiService.renewMembership();
    if (!mounted) return;
    if (renewed == null) {
      showKemekemToast(context, title: "Couldn't renew", message: UserMessages.genericFailure, isError: true);
      return;
    }
    setState(() => _membership = renewed);
    showKemekemToast(context, title: 'Renewed', message: renewed.planName);
  }

  Future<void> _showMembershipPlans() async {
    final plans = await ApiService.getMembershipPlans();
    if (!mounted) return;

    if (plans.isEmpty) {
      showKemekemToast(context, message: 'No membership plans available right now');
      return;
    }

    await showModalBottomSheet(
      context: context,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Membership plans', style: kemekemDisplay(context, size: 20)),
              const SizedBox(height: 4),
              Text(
                'Subscribe to unlock monthly cuts and product discounts',
                style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),
              ...plans.map((plan) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: KBentoTile(
                      padding: const EdgeInsets.all(14),
                      onTap: () async {
                        Navigator.pop(ctx);
                        final subscribed = await ApiService.subscribeMembership(plan.id);
                        if (!mounted) return;
                        if (subscribed == null) {
                          showKemekemToast(context,
                              title: "Couldn't subscribe", message: UserMessages.genericFailure, isError: true);
                          return;
                        }
                        setState(() => _membership = subscribed);
                        showKemekemToast(context, title: 'Subscribed', message: subscribed.planName);
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(plan.name,
                                    style:
                                        TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold)),
                                Text(
                                  '${plan.haircutsAllowed} haircuts • ${plan.beardTrimsAllowed} beard trims • ${plan.productDiscountPct.toStringAsFixed(0)}% off products',
                                  style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('${formatEtb(plan.monthlyPriceEtb)}/mo',
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openReview(AppointmentSummary appointment) async {
    final submitted = await showReviewSheet(context, appointment);
    if (submitted == true) {
      _loadData(silent: true);
      if (mounted) showKemekemToast(context, message: 'Thanks for your review!');
    }
  }

  Future<LoyaltySummary?> _pickLoyaltyAccount() async {
    if (_loyaltyAccounts.isEmpty) return null;
    if (_loyaltyAccounts.length == 1) return _loyaltyAccounts.first;

    return showModalBottomSheet<LoyaltySummary>(
      context: context,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Choose loyalty account', style: kemekemDisplay(context, size: 18)),
            ),
            ..._loyaltyAccounts.map(
              (account) => ListTile(
                title: Text(account.barberName),
                subtitle: Text('${account.pointsBalance} pts • ${account.vipTier}'),
                onTap: () => Navigator.pop(ctx, account),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _redeemLoyaltyPoints() async {
    if (!requireCustomerLinked(context, action: 'redeem loyalty points')) return;

    final account = await _pickLoyaltyAccount();
    if (account == null || !mounted) return;

    const minPoints = 100;
    if (account.pointsBalance < minPoints) {
      showKemekemToast(context, message: 'You need at least $minPoints points with ${account.barberName} to redeem.');
      return;
    }
    if (account.barberId.isEmpty) {
      showKemekemToast(context, message: 'This loyalty account is missing barber information.', isError: true);
      return;
    }

    final result = await ApiService.redeemLoyalty(barberId: account.barberId, pointsToRedeem: minPoints);
    if (!mounted) return;

    if (result.isSuccess && result.data != null) {
      showKemekemToast(
        context,
        title: 'Points redeemed',
        message: '${result.data!.pointsRedeemed} pts · ${formatEtb(result.data!.discountEtb)} off your next cut',
      );
      _loadData(silent: true);
    } else {
      showKemekemToast(
        context,
        title: "Couldn't redeem",
        message: result.isNetworkError ? UserMessages.cannotConnect : UserMessages.friendly(result.error),
        isError: true,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Payments

  List<AppointmentSummary> get _payableAppointments =>
      payableAppointments([..._upcomingAppointments, ..._reviewableAppointments]);

  Future<void> _openManualPayment({AppointmentSummary? preselected}) async {
    final submission = await showManualPaymentSheet(
      context,
      candidates: _payableAppointments,
      preselected: preselected,
    );
    if (submission == null || !mounted) return;
    _loadData(silent: true);
    await showPaymentReferenceReceipt(context, submission: submission, onViewPayments: _openPayments);
  }

  Future<void> _openPayments() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CustomerPaymentsScreen(onSubmitNew: () => _openManualPayment())),
    );
    if (mounted) _loadData(silent: true);
  }

  Future<void> _payDepositForAppointment(AppointmentSummary appt) async {
    final email = context.read<AuthState>().session?.email ?? '';
    if (email.isEmpty) {
      showKemekemToast(context, message: 'Sign in with your email to pay the deposit.', isError: true);
      return;
    }

    final result = await runDepositCheckout(context, appointmentId: appt.id, customerEmail: email);
    if (!mounted || result == null) return;

    switch (result.outcome) {
      case DepositOutcome.paid:
        showKemekemToast(context, title: 'Deposit confirmed', message: 'Your booking is active.');
        _loadData(silent: true);
        break;
      case DepositOutcome.pending:
        showKemekemToast(context,
            title: 'Payment pending', message: "We'll update your booking as soon as the deposit lands.");
        _loadData(silent: true);
        break;
      case DepositOutcome.cancelled:
        showKemekemToast(context,
            message: 'Your slot is still reserved. Pay the deposit from your bookings when ready.');
        break;
      case DepositOutcome.failed:
        showKemekemToast(
          context,
          title: 'Chapa unavailable',
          message: 'Paid by Telebirr or CBE Birr instead? Submit the reference and the cashier will verify it.',
        );
        _openManualPayment(preselected: appt);
        break;
    }
  }

  Future<void> _showPaymentStatus(AppointmentSummary appt) async {
    final status = await ApiService.getBookingStatus(appt.id);
    if (!mounted) return;
    if (status == null) {
      showKemekemToast(context, message: UserMessages.cannotConnect, isError: true);
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(appt.serviceName, style: kemekemDisplay(context, size: 20)),
              const SizedBox(height: 8),
              Row(
                children: [
                  KBadge(
                      label: _statusLabel(status.status),
                      color: status.depositPaid ? KemekemColors.success : KemekemColors.goldBright),
                  const SizedBox(width: 10),
                  Text(
                    'Deposit ${status.depositPaid ? 'paid' : 'due'} · ${formatEtb(status.depositEtb)}',
                    style: TextStyle(color: KemekemColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (status.needsDepositPayment)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: KemekemColors.goldBright, foregroundColor: Colors.black),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _payDepositForAppointment(appt);
                    },
                    child: const Text('Pay deposit', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                )
              else
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _loadData();
                    },
                    child: const Text('Refresh bookings'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'PENDING_PAYMENT':
        return 'AWAITING DEPOSIT';
      case 'BOOKED':
        return 'CONFIRMED';
      default:
        return status.replaceAll('_', ' ');
    }
  }

  // ---------------------------------------------------------------------------
  // Bookings / navigation

  Future<void> _cancelAppointment(AppointmentSummary appointment) async {
    final locale = Localizations.localeOf(context).toString();
    final when = appointment.startTime != null
        ? DateFormat('EEE, MMM d • HH:mm', locale).format(appointment.startTime!)
        : 'the scheduled time';
    final confirmed = await showKConfirmDialog(
      context,
      title: 'Cancel booking?',
      message: '${appointment.serviceName} with ${appointment.barberName ?? 'your barber'} on $when will be released.',
      confirmLabel: 'Cancel booking',
      cancelLabel: 'Keep',
      destructive: true,
      icon: Icons.event_busy_rounded,
    );
    if (!confirmed || !mounted) return;

    final result = await ApiService.cancelBooking(appointment.id);
    if (!mounted) return;

    if (result.isSuccess) {
      showKemekemToast(context, title: 'Booking cancelled', message: 'Your slot has been released.');
      await CustomerApi.cancelWaitlistForAppointment(appointment.id);
      _loadData(silent: true);
    } else {
      showKemekemToast(
        context,
        title: "Couldn't cancel",
        message: result.isNetworkError ? UserMessages.cannotConnect : UserMessages.friendly(result.error),
        isError: true,
      );
    }
  }

  Future<void> _openAppointments() async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomerAppointmentsScreen(
          initial: _upcomingAppointments,
          onPayDeposit: _payDepositForAppointment,
          onPaymentStatus: _showPaymentStatus,
          onSubmitReference: (appt) => _openManualPayment(preselected: appt),
        ),
      ),
    );
    if (mounted) _loadData(silent: changed != true);
  }

  BookingPrefill? _rebookPrefill() {
    if (_lastCut == null) return null;
    return BookingPrefill(
      branchId: context.read<AppBranchState>().selectedBranchId,
      serviceName: _lastCut!.serviceName,
      barberId: _lastCut!.barberId,
      styleNotes: _lastCut!.guardSides.isNotEmpty ? 'Guard: ${_lastCut!.guardSides}' : null,
    );
  }

  Future<void> _openBooking({BookingPrefill? prefill}) async {
    if (!requireCustomerLinked(context, action: 'book an appointment')) return;

    final booked = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => BookingFlowScreen(prefill: prefill ?? _rebookPrefill())),
    );
    if (booked == true) _loadData();
  }

  Future<void> _openProfile() async {
    if (!requireCustomerLinked(context, action: 'edit your profile')) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomerProfileScreen()));
    if (mounted) _loadData();
  }

  void _openPassport() {
    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final id = customerId(session, profileState);
    if (id.isEmpty) {
      showKemekemToast(context, message: 'Your account is not linked to a customer profile yet.', isError: true);
      return;
    }
    showHaircutPassportSheet(context, customerId: id);
  }

  void _openBranchReviews(DiscoveryBranch branch) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BranchReviewsScreen(branchId: branch.id, branchName: branch.name)),
    );
  }

  void _openDiscovery(int tab) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => DiscoveryHubScreen(initialTab: tab)));
  }

  // ---------------------------------------------------------------------------
  // Build

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final branchState = context.watch<AppBranchState>();
    final session = context.watch<AuthState>().session;
    final profileState = context.watch<CustomerProfileState>();

    if (!branchState.hasBranch) {
      return Scaffold(
        backgroundColor: KemekemColors.bg,
        body: branchState.loading ? const _HomeSkeleton() : _NoBranchPrompt(branchState: branchState),
      );
    }

    final Widget body;
    if (_loading) {
      body = const _HomeSkeleton();
    } else if (_error != null) {
      body = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: KEmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load your home screen",
            description: _error,
            actionLabel: 'Retry',
            onAction: _loadData,
          ),
        ),
      );
    } else {
      body = _buildLoaded(l10n, branchState, session, profileState);
    }

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      extendBody: true,
      floatingActionButton: _error == null && !_loading
          ? FloatingActionButton.extended(
              onPressed: _openBooking,
              backgroundColor: KemekemColors.goldBright,
              foregroundColor: Colors.black,
              elevation: 8,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.bookNow, style: const TextStyle(fontWeight: FontWeight.w800)),
            )
          : null,
      body: body,
    );
  }

  Widget _buildLoaded(
      AppLocalizations l10n, AppBranchState branchState, AuthSession? session, CustomerProfileState profileState) {
    final name = customerDisplayName(session, profileState);
    final locale = Localizations.localeOf(context).toString();
    final today = DateFormat('EEEE, MMM d', locale).format(DateTime.now());
    final lastVisit = _reviewableAppointments.isNotEmpty ? _reviewableAppointments.first : null;
    final requiredActions = _buildRequiredActionsSection(session, profileState);
    final isAmharic = context.watch<AppLocaleState>().isAmharic;

    return RefreshIndicator(
      color: KemekemColors.goldBright,
      onRefresh: _loadData,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: KHeroBackground(
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                    color: KemekemColors.goldBright, borderRadius: BorderRadius.circular(10)),
                                child: Icon(Icons.content_cut_rounded, color: Colors.black, size: 20),
                              ),
                              const SizedBox(width: 10),
                              Text('KEMEKEM',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1.5,
                                      fontSize: 15,
                                      color: KemekemColors.goldBright)),
                            ],
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: KemekemColors.surfaceElevated,
                              borderRadius: BorderRadius.circular(KemekemRadii.pill),
                              border: Border.all(color: KemekemColors.border),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: Text(
                                    isAmharic ? 'EN' : 'አማ',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold, color: KemekemColors.goldBright, fontSize: 13),
                                  ),
                                  tooltip: l10n.languageToggle,
                                  onPressed: () => context.read<AppLocaleState>().toggleLocale(),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.person_outline_rounded, size: 20),
                                  tooltip: 'Profile',
                                  onPressed: _openProfile,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.history_rounded, size: 20),
                                  tooltip: 'Haircut passport',
                                  onPressed: _openPassport,
                                ),
                                IconButton(
                                  icon: const Icon(Icons.notifications_none_rounded, size: 20),
                                  tooltip: 'Notifications',
                                  onPressed: () => showNotificationsSheet(context),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Text('Hey, $name',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: kemekemDisplay(context, size: 34)),
                      Text(today, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 15)),
                      const SizedBox(height: 22),
                      KSearchBar(hint: 'Search barbershops, areas…', onTap: () => _openDiscovery(1)),
                      if (_waitlistOffers.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        ..._waitlistOffers.asMap().entries.map((entry) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: KFadeSlideIn(index: entry.key, child: _buildWaitlistOffer(entry.value, locale)),
                            )),
                      ],
                      if (requiredActions != null) requiredActions,
                      const SizedBox(height: 22),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          KQuickAction(
                              icon: Icons.calendar_month_rounded,
                              label: 'Book',
                              highlight: true,
                              onTap: () => _openBooking()),
                          KQuickAction(
                            icon: Icons.groups_rounded,
                            label: _myQueueItem != null ? 'In queue' : 'Queue',
                            onTap: _myQueueItem != null ? _confirmLeaveQueue : _joinQueue,
                          ),
                          KQuickAction(icon: Icons.badge_rounded, label: 'Passport', onTap: _openPassport),
                          KQuickAction(icon: Icons.explore_rounded, label: 'Explore', onTap: () => _openDiscovery(0)),
                        ],
                      ),
                      if (_lastCut != null || lastVisit != null) ...[
                        const SizedBox(height: 28),
                        Text('Book again', style: kemekemLabel(color: KemekemColors.textSecondary)),
                        const SizedBox(height: 12),
                        KRebookCard(
                          barberName: _lastCut?.barberName ?? lastVisit?.barberName ?? 'Your barber',
                          serviceName: _lastCut?.serviceName ?? lastVisit?.serviceName ?? 'Last service',
                          rating: _rebookBarberRating ?? 0,
                          onBook: () => _openBooking(),
                        ),
                      ],
                      const SizedBox(height: 8),
                      _buildNearbySection(l10n, branchState),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            sliver: SliverToBoxAdapter(child: _buildBentoDashboard(l10n)),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitlistOffer(WaitlistOffer offer, String locale) {
    return KBentoTile(
      gradient: KemekemGradients.shop(2),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, color: KemekemColors.goldBright),
              const SizedBox(width: 8),
              Expanded(child: Text('Waitlist slot open!', style: kemekemDisplay(context, size: 16))),
            ],
          ),
          const SizedBox(height: 8),
          Text('${offer.serviceName} with ${offer.barberName}',
              style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
          Text(
            DateFormat('EEE, MMM d • HH:mm', locale).format(offer.offeredStartTime),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          if (offer.depositEtb > 0)
            Text('Deposit: ${formatEtb(offer.depositEtb)}', style: kemekemLabel(color: KemekemColors.goldBright)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _declineWaitlistOffer(offer),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: KemekemColors.goldBright,
                    foregroundColor: Colors.black,
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: () => _acceptWaitlistOffer(offer),
                  child: const Text('Accept & book'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget? _buildRequiredActionsSection(AuthSession? session, CustomerProfileState profileState) {
    final phone = customerPhone(session, profileState);
    final hasPhone = phone.isNotEmpty;
    AppointmentSummary? pendingDepositAppt;
    for (final appt in _upcomingAppointments) {
      if (appt.status == 'PENDING_PAYMENT') {
        pendingDepositAppt = appt;
        break;
      }
    }
    final pendingReviewAppt = _reviewableAppointments.isNotEmpty ? _reviewableAppointments.first : null;
    ManualPaymentSubmission? rejectedPayment;
    for (final p in _recentPayments) {
      if (p.isRejected) {
        rejectedPayment = p;
        break;
      }
    }

    if (hasPhone && pendingDepositAppt == null && pendingReviewAppt == null && rejectedPayment == null) {
      return null;
    }

    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('ACTION REQUIRED', style: kemekemLabel(color: KemekemColors.goldBright)),
          const SizedBox(height: 10),
          if (!hasPhone) ...[
            KBentoTile(
              onTap: _openProfile,
              light: true,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: KemekemColors.goldBright.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.person_add_alt_1_rounded, color: Colors.black, size: 22),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Complete your profile',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black)),
                        Text('Add your phone for 1-tap bookings',
                            style: TextStyle(color: Colors.black54, fontSize: 12)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Colors.black54),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (pendingDepositAppt != null) ...[
            KBentoTile(
              onTap: () => _payDepositForAppointment(pendingDepositAppt!),
              gradient: KemekemGradients.shop(2),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: KemekemColors.goldBright, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.payment_rounded, color: Colors.black, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Deposit due · ${formatEtb(pendingDepositAppt.servicePriceEtb)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                        ),
                        Text(
                          '${pendingDepositAppt.serviceName} with ${pendingDepositAppt.barberName ?? "barber"}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  KBadge(label: 'PAY', color: KemekemColors.goldBright),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (rejectedPayment != null) ...[
            KBentoTile(
              onTap: _openPayments,
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: KemekemColors.error, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('A payment was rejected',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                        Text(
                          rejectedPayment.verifierNotes?.trim().isNotEmpty == true
                              ? rejectedPayment.verifierNotes!.trim()
                              : 'Tap to see why and resubmit',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: KemekemColors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (pendingReviewAppt != null)
            KBentoTile(
              onTap: () => _openReview(pendingReviewAppt),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.rate_review_outlined, color: KemekemColors.goldBright, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Rate your cut with ${pendingReviewAppt.barberName ?? "your barber"}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white),
                        ),
                        Text('${pendingReviewAppt.serviceName} · Tap to leave feedback',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  Icon(Icons.star_rounded, color: KemekemColors.goldBright, size: 20),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNearbySection(AppLocalizations l10n, AppBranchState branchState) {
    DiscoveryBranch? selectedBranch;
    for (final b in _discoveryBranches) {
      if (b.id == branchState.selectedBranchId) {
        selectedBranch = b;
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KSectionHeader(
          title: l10n.nearbyBranches,
          action: selectedBranch != null ? 'Reviews' : 'Map',
          onAction: selectedBranch != null ? () => _openBranchReviews(selectedBranch!) : () => _openDiscovery(0),
        ),
        const SizedBox(height: 12),
        if (_discoveryBranches.isEmpty)
          KBentoTile(
            onTap: () => _openDiscovery(0),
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
                  child: Icon(Icons.map_rounded, color: KemekemColors.goldBright),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Explore on the map', style: kemekemDisplay(context, size: 16)),
                      Text('Find Kemekem shops near you',
                          style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
              ],
            ),
          )
        else
          SizedBox(
            height: 340,
            child: ListView.separated(
              padding: EdgeInsets.zero,
              scrollDirection: Axis.horizontal,
              itemCount: _discoveryBranches.length,
              separatorBuilder: (_, __) => const SizedBox(width: 16),
              itemBuilder: (_, index) {
                final branch = _discoveryBranches[index];
                return KFadeSlideIn(
                  index: index,
                  child: PremiumShopCard(
                    index: index,
                    name: branch.name,
                    area: branch.area,
                    barberCount: branch.barberCount,
                    distance:
                        branch.distanceKm > 0 ? '${branch.distanceKm.toStringAsFixed(1)} km' : branch.locationCity,
                    selected: branch.id == branchState.selectedBranchId,
                    onTap: () => branchState.selectBranch(branch.id),
                    onBook: _openBooking,
                    onReviews: () => _openBranchReviews(branch),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildBentoDashboard(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loyalty != null) ...[
                Expanded(
                  flex: 2,
                  child: KBentoTile(
                    onTap: _redeemLoyaltyPoints,
                    gradient: KemekemGradients.avatar('loyalty'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('LOYALTY', style: kemekemLabel(color: KemekemColors.goldBright)),
                        Text('${_loyalty!.pointsBalance}', style: kemekemDisplay(context, size: 36)),
                        KBadge(
                          label: _loyaltyAccounts.length > 1
                              ? '${_loyalty!.vipTier} • ${_loyaltyAccounts.length} barbers'
                              : _loyalty!.vipTier,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(flex: 3, child: _buildQueueBento()),
            ],
          ),
        ),
        if (_upcomingAppointments.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildUpcomingBento(),
        ],
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildMembershipBento()),
              const SizedBox(width: 12),
              Expanded(child: _buildPaymentsBento()),
            ],
          ),
        ),
        if (_reviewableAppointments.isNotEmpty) ...[const SizedBox(height: 12), _buildReviewBento()],
        if (_qrBranch != null) ...[const SizedBox(height: 12), _buildQrBento(l10n)],
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildUpcomingBento() {
    final booked = _upcomingAppointments.where((a) => a.status == 'BOOKED' || a.status == 'PENDING_PAYMENT').toList();
    final active =
        _upcomingAppointments.where((a) => a.status == 'ARRIVED' || a.status == 'IN_SERVICE').take(2).toList();
    final hasMore = booked.length > 3;

    return KBentoTile(
      light: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(active.isNotEmpty && booked.isEmpty ? 'IN PROGRESS' : 'UPCOMING',
                      style: kemekemLabel(color: Colors.black45))),
              TextButton(
                onPressed: _openAppointments,
                style: TextButton.styleFrom(
                    minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 10)),
                child: Text(
                  hasMore ? 'See all (${booked.length})' : 'See all',
                  style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w700, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...booked.take(3).toList().asMap().entries.map((entry) => KFadeSlideIn(
                index: entry.key,
                child: CustomerAppointmentRow(
                  appointment: entry.value,
                  onCancel: () => _cancelAppointment(entry.value),
                  onPayDeposit: () => _payDepositForAppointment(entry.value),
                  onPaymentStatus: () => _showPaymentStatus(entry.value),
                ),
              )),
          if (active.isNotEmpty) ...[
            if (booked.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('IN PROGRESS', style: kemekemLabel(color: Colors.black45)),
              const SizedBox(height: 10),
            ],
            ...active.asMap().entries.map((entry) => KFadeSlideIn(
                  index: entry.key,
                  child: CustomerAppointmentRow(
                    appointment: entry.value,
                    onSubmitReference: () => _openManualPayment(preselected: entry.value),
                  ),
                )),
          ],
        ],
      ),
    );
  }

  Widget _buildQueueBento() {
    final position = _myQueuePosition();
    final waiting = _waitingQueue();
    final waitingCount = waiting.length;
    final serverEta = waiting.isNotEmpty ? waiting.last.estimatedWaitMinutes : null;
    final isMyTurn = _myQueueItem != null && (_myQueueItem!.status == 'NOTIFIED' || position == 1);

    return KBentoTile(
      light: true,
      onTap: _myQueueItem == null ? _joinQueue : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('LIVE QUEUE', style: kemekemLabel(color: Colors.black45)),
              const Spacer(),
              Tooltip(
                message: _wsConnected ? 'Live updates on' : 'Reconnecting…',
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: _wsConnected ? KemekemColors.success : Colors.orange),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          KLiveAnnouncement(
            announcement: isMyTurn ? "It's your turn — head to the chair" : null,
            child: KCrossFade(
              value: '${_myQueueItem?.id}:$isMyTurn:${position ?? waitingCount}:${serverEta ?? -1}',
              child: (_myQueueItem == null || position == null)
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (serverEta != null) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              const Text('~', style: TextStyle(color: Colors.black, fontSize: 26)),
                              KAnimatedNumber(
                                value: serverEta,
                                style: kemekemDisplay(context, size: 26, color: Colors.black),
                              ),
                              const Text(' min', style: TextStyle(color: Colors.black, fontSize: 26)),
                            ],
                          ),
                          Text('$waitingCount ahead · tap to join',
                              style: const TextStyle(color: Colors.black54, fontSize: 12)),
                        ] else ...[
                          Text('No one waiting', style: kemekemDisplay(context, size: 20, color: Colors.black)),
                          const Text('Wait time shown after you join',
                              style: TextStyle(color: Colors.black54, fontSize: 12)),
                        ],
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        isMyTurn
                            ? Text('Your turn', style: kemekemDisplay(context, size: 24, color: Colors.black))
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  const Text('#', style: TextStyle(color: Colors.black, fontSize: 32)),
                                  KAnimatedNumber(
                                    value: position,
                                    style: kemekemDisplay(context, size: 32, color: Colors.black),
                                  ),
                                ],
                              ),
                        Text(
                          isMyTurn ? 'Head to the chair' : '~${_myQueueItem!.estimatedWaitMinutes} min left',
                          style: const TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        TextButton.icon(
                          onPressed: _confirmLeaveQueue,
                          icon: Icon(Icons.exit_to_app, size: 16, color: KemekemColors.error),
                          label: Text('Leave queue', style: TextStyle(color: KemekemColors.error, fontSize: 12)),
                          style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48), padding: const EdgeInsets.symmetric(horizontal: 8)),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMembershipBento() {
    final membership = _membership;
    return KBentoTile(
      onTap: membership != null ? _renewMembership : _showMembershipPlans,
      child: membership == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.workspace_premium_rounded, color: KemekemColors.gold, size: 28),
                const SizedBox(height: 8),
                const Text('Membership', style: TextStyle(fontWeight: FontWeight.w700)),
                Text('VIP plans', style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KBadge(label: membership.planName.toUpperCase(), compact: true),
                const SizedBox(height: 8),
                Text('${membership.remainingHaircuts} cuts left',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              ],
            ),
    );
  }

  Widget _buildPaymentsBento() {
    final pending = _recentPayments.where((p) => p.isPending).length;
    final rejected = _recentPayments.where((p) => p.isRejected).length;
    final String subtitle;
    final Color subtitleColor;
    if (rejected > 0) {
      subtitle = '$rejected rejected';
      subtitleColor = KemekemColors.error;
    } else if (pending > 0) {
      subtitle = '$pending pending';
      subtitleColor = KemekemColors.goldBright;
    } else if (_recentPayments.isNotEmpty) {
      subtitle = 'All verified';
      subtitleColor = KemekemColors.success;
    } else {
      subtitle = 'Telebirr · CBE Birr';
      subtitleColor = KemekemColors.textMuted;
    }

    return KBentoTile(
      onTap: _openPayments,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long_rounded, color: KemekemColors.goldBright, size: 28),
          const SizedBox(height: 8),
          const Text('Payments', style: TextStyle(fontWeight: FontWeight.w700)),
          Text(subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: subtitleColor, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildReviewBento() {
    final next = _reviewableAppointments.first;
    return KBentoTile(
      gradient: LinearGradient(colors: [Color(0xFF2A1F0A), KemekemColors.surfaceElevated]),
      onTap: () => _openReview(next),
      child: Row(
        children: [
          Icon(Icons.star_rounded, color: KemekemColors.goldBright, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Rate your last visit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                Text(next.serviceName,
                    style: TextStyle(color: KemekemColors.textMuted, fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
        ],
      ),
    );
  }

  Widget _buildQrBento(AppLocalizations l10n) {
    final qr = _qrBranch!;
    return KBentoTile(
      light: true,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child:
                QrImageView(data: qr.qrBookingUrl, version: QrVersions.auto, size: 64, backgroundColor: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.branchQr.toUpperCase(), style: kemekemLabel(color: Colors.black45, spacing: 1)),
                Text(qr.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black)),
                Text('Scan to book · ${qr.area}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    return const SafeArea(
      child: Padding(
        padding: EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KShimmer(width: 120, height: 24, radius: 8),
            SizedBox(height: 20),
            KShimmer(width: double.infinity, height: 52, radius: 28),
            SizedBox(height: 24),
            KShimmer(width: 180, height: 20),
            SizedBox(height: 16),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: NeverScrollableScrollPhysics(),
              child: Row(children: [
                KShimmer(width: 272, height: 280, radius: 28),
                SizedBox(width: 16),
                KShimmer(width: 272, height: 280, radius: 28),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown until a branch is resolved: lets the customer pick one, or retry the branch load.
class _NoBranchPrompt extends StatelessWidget {
  final AppBranchState branchState;

  const _NoBranchPrompt({required this.branchState});

  @override
  Widget build(BuildContext context) {
    final branches = branchState.activeBranches;
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.storefront_rounded, size: 56, color: KemekemColors.goldBright),
              const SizedBox(height: 16),
              Text('Choose a branch', textAlign: TextAlign.center, style: kemekemDisplay(context, size: 24)),
              const SizedBox(height: 8),
              Text(
                branches.isEmpty
                    ? "We couldn't load the branch list. Check your connection and try again."
                    : 'Pick the Kemekem shop you want to see the live queue and bookings for.',
                textAlign: TextAlign.center,
                style: TextStyle(color: KemekemColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 24),
              ...branches.map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: KBentoTile(
                      onTap: () => branchState.selectBranch(b.id),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(Icons.location_on_outlined, color: KemekemColors.goldBright),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(b.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text(b.area, style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
                        ],
                      ),
                    ),
                  )),
              if (branches.isEmpty) ...[
                KPrimaryButton(label: 'Retry', inverted: true, onPressed: () => branchState.refreshBranches()),
              ] else ...[
                TextButton(
                  onPressed: () => branchState.refreshBranches(),
                  style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: Text('Refresh list', style: TextStyle(color: KemekemColors.goldBright)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
