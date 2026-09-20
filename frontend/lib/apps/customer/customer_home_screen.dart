import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/models/models.dart';
import '../../core/models/auth_session.dart';

import '../../core/models/booking_prefill.dart';
import '../../core/services/api/customer_api.dart';
import '../../core/services/api_service.dart';
import 'package:file_picker/file_picker.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/app_locale_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/customer_guard.dart';
import '../../core/services/customer_profile_state.dart';
import '../../core/services/deposit_payment_service.dart';
import '../../core/services/queue_helpers.dart';
import '../../core/services/queue_websocket_service.dart';
import '../../core/services/session_helpers.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/k_widgets.dart';
import 'booking_flow_screen.dart';
import 'branch_reviews_screen.dart';
import 'customer_profile_screen.dart';
import 'discovery_hub_screen.dart';
import 'review_sheet.dart';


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
  double? _rebookBarberRating;
  HaircutHistoryItem? _lastCut;
  bool _loading = true;
  String? _error;
  bool _wsConnected = false;
  Timer? _refreshTimer;
  final QueueWebSocketService _queueWs = QueueWebSocketService();
  String? _connectedBranchId;

  final TextEditingController _txRefController = TextEditingController();
  String _manualPaymentMethod = 'TELEBIRR';

  @override
  void initState() {
    super.initState();
    _queueWs.onQueueUpdate = _applyQueueUpdate;
    _queueWs.onConnectionChanged = (connected) {
      if (mounted) setState(() => _wsConnected = connected);
    };
    _refreshTimer = Timer.periodic(const Duration(seconds: 60), (_) => _loadData(silent: true));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.watch<AppBranchState>().selectedBranchId;
    if (_connectedBranchId != branchId) {
      _connectedBranchId = branchId;
      _queueWs.disconnect();
      _queueWs.connect(branchId);
      _loadData();
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _queueWs.disconnect();
    _txRefController.dispose();
    super.dispose();
  }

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
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final profileState = context.read<CustomerProfileState>();
    final session = context.read<AuthState>().session;
    if (session?.customerId != null) {
      await profileState.loadForSession(session);
    }

    final qrBranchPreview = await ApiService.getBranchQr(branchId);
    final lat = qrBranchPreview?.latitude ?? 9.0100;
    final lng = qrBranchPreview?.longitude ?? 38.7600;

    final results = await Future.wait([
      ApiService.getLiveShopStatus(branchId),
      ApiService.getMyLoyalty(),
      ApiService.getMyMembership(),
      ApiService.getReviewableAppointments(),
      ApiService.getDiscoveryBranches(lat: lat, lng: lng),
      ApiService.getBranchQr(branchId),
      ApiService.getWaitlistOffers(),
      ApiService.getUpcomingAppointments(),
    ]);
    final liveShop = results[0] as LiveShopStatus?;
    final loyaltyList = results[1] as List<LoyaltySummary>;
    final membership = results[2] as CustomerMembershipSummary?;
    final reviewable = results[3] as List<AppointmentSummary>;
    final discovery = results[4] as List<DiscoveryBranch>;
    final qrBranch = results[5] as DiscoveryBranch?;
    final waitlistOffers = results[6] as List<WaitlistOffer>;
    final upcoming = results[7] as List<AppointmentSummary>;

    if (!mounted) return;

    if (liveShop == null) {
      setState(() {
        _loading = false;
        _error = 'Cannot reach backend. Run: make up && make boot-backend';
      });
      return;
    }

    final phone = customerPhone(session, profileState);
    final myItem = _resolveQueueItem(liveShop.queue, phone, _myQueueItem);

    double? rebookRating;
    final rebookSource = reviewable.isNotEmpty ? reviewable.first : (upcoming.isNotEmpty ? upcoming.first : null);
    HaircutHistoryItem? lastCut;
    if (session?.customerId != null) {
      lastCut = await CustomerApi.getLastCut(session!.customerId!);
    }

    if (rebookSource?.barberId != null) {
      final catalog = await ApiService.getBookingCatalog(branchId);
      if (catalog != null) {
        for (final barber in catalog.barbers) {
          if (barber.id == rebookSource!.barberId) {
            rebookRating = barber.rating;
            break;
          }
        }
      }
    } else if (lastCut?.barberId != null) {
      final catalog = await ApiService.getBookingCatalog(branchId);
      if (catalog != null) {
        for (final barber in catalog.barbers) {
          if (barber.id == lastCut!.barberId) {
            rebookRating = barber.rating;
            break;
          }
        }
      }
    }

    setState(() {
      _liveShop = liveShop;
      _myQueueItem = myItem;
      _loyaltyAccounts = loyaltyList;
      _loyalty = loyaltyList.isNotEmpty
          ? loyaltyList.reduce((a, b) => a.pointsBalance >= b.pointsBalance ? a : b)
          : null;
      _membership = membership;
      _reviewableAppointments = reviewable;
      _discoveryBranches = discovery;
      _qrBranch = qrBranch;
      _waitlistOffers = waitlistOffers.where((o) => o.status == 'OFFERED').toList();
      _upcomingAppointments = upcoming;
      _rebookBarberRating = rebookRating;
      _lastCut = lastCut;
      _loading = false;
      _error = null;
    });
  }

  Future<void> _acceptWaitlistOffer(WaitlistOffer offer) async {
    setState(() => _loading = true);
    var confirmation = await ApiService.acceptWaitlistOffer(offer.waitlistEntryId);
    if (!mounted) return;

    if (confirmation == null) {
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not accept waitlist offer. It may have expired.')),
      );
      return;
    }

    if (confirmation.needsDepositPayment) {
      final session = context.read<AuthState>().session;
      final paid = await DepositPaymentService.payDepositAndPoll(
        appointmentId: confirmation.appointmentId,
        customerEmail: session?.email ?? 'customer@kemekem.et',
      );
      if (paid != null) confirmation = paid;
    }

    if (!mounted) return;
    setState(() => _loading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          confirmation.depositPaid || !confirmation.needsDepositPayment
              ? 'Booked ${confirmation.serviceName} · ${DateFormat('EEE HH:mm').format(confirmation.startTime)}'
              : 'Slot reserved — complete deposit in Chapa to confirm',
        ),
      ),
    );
    _loadData(silent: true);
  }

  Future<void> _declineWaitlistOffer(WaitlistOffer offer) async {
    final ok = await ApiService.declineWaitlistOffer(offer.waitlistEntryId);
    if (!mounted) return;
    if (ok) {
      setState(() => _waitlistOffers.removeWhere((o) => o.waitlistEntryId == offer.waitlistEntryId));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Offer declined')),
      );
    }
  }

  Future<void> _renewMembership() async {
    final renewed = await ApiService.renewMembership();
    if (!mounted) return;
    if (renewed == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not renew membership')),
      );
      return;
    }
    setState(() => _membership = renewed);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Renewed ${renewed.planName}')),
    );
  }

  Future<void> _showMembershipPlans() async {
    final plans = await ApiService.getMembershipPlans();
    if (!mounted) return;

    if (plans.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No membership plans available')),
      );
      return;
    }

    await showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: const Color(0xFF1E1E1E),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Membership Plans',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 4),
            const Text(
              'Subscribe to unlock monthly cuts and product discounts',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 16),
            ...plans.map((plan) => Card(
                  color: Colors.black54,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text(plan.name, style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      '${plan.haircutsAllowed} haircuts • ${plan.beardTrimsAllowed} beard trims • ${plan.productDiscountPct.toStringAsFixed(0)}% product discount',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    trailing: Text(
                      '${plan.monthlyPriceEtb.toStringAsFixed(0)} ETB/mo',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    onTap: () async {
                      Navigator.pop(ctx);
                      final subscribed = await ApiService.subscribeMembership(plan.id);
                      if (!mounted) return;
                      if (subscribed == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Could not subscribe')),
                        );
                        return;
                      }
                      setState(() => _membership = subscribed);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Subscribed to ${subscribed.planName}')),
                      );
                    },
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Future<void> _openReview(AppointmentSummary appointment) async {
    final submitted = await showReviewSheet(context, appointment);
    if (submitted == true) {
      _loadData(silent: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thanks for your review!')),
        );
      }
    }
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
        title: 'Already In Queue',
        message: 'You are currently in the live queue as #${existing.queueNumber}.',
        isError: false,
      );
      return;
    }

    final result = await ApiService.joinQueue(
      branchId,
      customerDisplayName(session, profileState),
      phone,
    );

    if (!mounted) return;

    if (!result.isSuccess || result.data == null) {
      showKemekemToast(
        context,
        title: 'Queue Unavailable',
        message: result.error ?? 'Could not join the walk-in queue. Please try again.',
        isError: true,
      );
      return;
    }

    final item = result.data!;
    setState(() => _myQueueItem = item);
    showKemekemToast(
      context,
      title: 'Queue Confirmed',
      message: 'Joined live queue as #${item.queueNumber} • Est. wait: ${item.estimatedWaitMinutes} min',
      isError: false,
    );
    _loadData(silent: true);
  }

  Future<void> _leaveQueue() async {
    if (_myQueueItem == null) return;

    final result = await ApiService.leaveQueue(_myQueueItem!.id);
    if (!mounted) return;

    if (result.isSuccess) {
      setState(() => _myQueueItem = null);
      showKemekemToast(
        context,
        title: 'Left Queue',
        message: 'You have been removed from the walk-in queue.',
        isError: false,
      );
      _loadData(silent: true);
    } else {
      showKemekemToast(
        context,
        title: 'Action Failed',
        message: result.error ?? 'Could not leave the queue.',
        isError: true,
      );
    }
  }


  void _showManualPaymentModal() {

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      backgroundColor: const Color(0xFF1E1E1E),
      builder: (ctx) => Padding(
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
                Icon(Icons.receipt_long_rounded, color: Colors.amber, size: 28),
                SizedBox(width: 8),
                Text(
                  'Submit Payment Receipt',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Transferred via Telebirr or CBE Birr? Enter your transaction reference (TxRef) below for cashier validation.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            StatefulBuilder(
              builder: (ctx, setModalState) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _manualPaymentMethod,
                      dropdownColor: Colors.grey.shade900,
                      decoration: const InputDecoration(labelText: 'Payment method'),
                      items: const [
                        DropdownMenuItem(value: 'TELEBIRR', child: Text('Telebirr')),
                        DropdownMenuItem(value: 'CBE_BIRR', child: Text('CBE Birr')),
                      ],
                      onChanged: (v) => setModalState(() => _manualPaymentMethod = v ?? 'TELEBIRR'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _txRefController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Transaction reference (TxRef)',
                        labelStyle: const TextStyle(color: Colors.amber),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.amber,
                        foregroundColor: Colors.black,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () async {
                        final txRef = _txRefController.text.trim();
                        if (txRef.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Enter your transaction reference')),
                          );
                          return;
                        }

                        if (!requireCustomerPhone(context, action: 'submit a payment')) return;

                        final session = context.read<AuthState>().session;
                        final profileState = context.read<CustomerProfileState>();
                        final id = customerId(session, profileState);
                        final phone = customerPhone(session, profileState);

                        Navigator.pop(context);
                        final appt = _upcomingAppointments.isNotEmpty
                            ? _upcomingAppointments.first
                            : (_reviewableAppointments.isNotEmpty ? _reviewableAppointments.first : null);
                        final result = await ApiService.submitManualPayment(
                          appointmentId: appt?.id,
                          customerId: id,
                          senderName: customerDisplayName(session, profileState),
                          senderPhone: phone,
                          paymentMethod: _manualPaymentMethod,
                          transactionReference: txRef,
                          amountEtb: appt?.servicePriceEtb ?? 500,
                        );
                        if (!mounted) return;
                        if (result.isSuccess) {
                          _showTransactionQrDialog(
                            txRef,
                            appt?.servicePriceEtb ?? 500,
                            customerDisplayName(session, profileState),
                          );
                          _loadData(silent: true);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(result.error ?? 'Failed to submit payment')),
                          );
                        }
                      },
                      icon: const Icon(Icons.send),
                      label: const Text('Submit Payment Receipt'),
                    ),
                  ],
                );

              },
            ),
          ],
        ),
      ),
    );
  }

  void _showTransactionQrDialog(String txRef, double amount, String senderName) {
    final qrData = 'kemekem://verify-payment?txRef=$txRef&amount=$amount&senderName=${Uri.encodeComponent(senderName)}';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: KemekemColors.goldBright.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: KemekemColors.goldBright),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.qr_code_scanner_rounded, color: KemekemColors.goldBright, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'SHOW THIS SCREEN TO YOUR BARBER',
                    style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Your payment receipt is ready',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              'Show this QR receipt to your barber so they can verify and confirm your service in 1 tap.',
              style: TextStyle(color: KemekemColors.textMuted, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 16)],
              ),
              child: QrImageView(
                data: qrData,
                version: QrVersions.auto,
                size: 210,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Transaction Reference (TxRef)', style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
                        Text(txRef, style: const TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 14)),
                        Text('$senderName • ${amount.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy_rounded, color: KemekemColors.goldBright),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: txRef));
                      showKemekemToast(ctx, title: 'Copied', message: 'TxRef copied to clipboard');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: KemekemColors.goldBright,
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }


  Future<void> _showNotifications() async {
    final logs = await ApiService.getMyNotifications();
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        maxChildSize: 0.9,
        minChildSize: 0.35,
        builder: (_, controller) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(width: 40, height: 4, decoration: BoxDecoration(color: KemekemColors.border, borderRadius: BorderRadius.circular(2))),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Notifications', style: kemekemDisplay(context, size: 22)),
            ),
            Expanded(
              child: logs.isEmpty
                  ? Center(child: Text('No messages yet', style: kemekemLabel()))
                  : ListView.builder(
                      controller: controller,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      itemCount: logs.length,
                      itemBuilder: (_, i) {
                        final log = logs[i];
                        return KBentoTile(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(log.messageType, style: const TextStyle(fontWeight: FontWeight.w700, color: KemekemColors.goldBright)),
                              Text(log.recipientPhone, style: const TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                              const SizedBox(height: 8),
                              Text(log.payload, style: const TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancelAppointment(AppointmentSummary appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: Text(
          '${appointment.serviceName} with ${appointment.barberName ?? 'your barber'} on ${appointment.startTime != null ? DateFormat('EEE, MMM d • HH:mm').format(appointment.startTime!) : 'scheduled time'}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: KemekemColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final result = await ApiService.cancelBooking(appointment.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Booking cancelled' : (result.error ?? 'Could not cancel booking'))),
    );
    if (result.isSuccess) {
      await CustomerApi.cancelWaitlistForAppointment(appointment.id);
      _loadData(silent: true);
    }
  }

  Future<LoyaltySummary?> _pickLoyaltyAccount() async {
    if (_loyaltyAccounts.isEmpty) return null;
    if (_loyaltyAccounts.length == 1) return _loyaltyAccounts.first;

    return showModalBottomSheet<LoyaltySummary>(
      context: context,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Need at least $minPoints points with ${account.barberName}')),
      );
      return;
    }

    if (account.barberId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Loyalty account is missing barber information')),
      );
      return;
    }

    final result = await ApiService.redeemLoyalty(barberId: account.barberId, pointsToRedeem: minPoints);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? 'Redeemed ${result.data!.pointsRedeemed} pts · ${result.data!.discountEtb.toStringAsFixed(0)} ETB off'
              : (result.error ?? 'Could not redeem points'),
        ),
      ),
    );
    if (result.isSuccess) _loadData(silent: true);
  }

  void _showHaircutPassport() async {
    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final id = customerId(session, profileState);
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Customer profile not linked to this account')),
      );
      return;
    }
    final passport = await ApiService.getCustomerPassport(id);
    final history = await ApiService.getHaircutHistory(id);
    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        minChildSize: 0.3,
        builder: (_, scrollController) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('YOUR HAIRCUT PASSPORT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18))),
                  TextButton.icon(
                    onPressed: () async {
                      final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                      if (picked == null || picked.files.single.bytes == null) return;
                      final url = await CustomerApi.uploadCustomerHaircutPhoto(
                        customerId: id,
                        fileBytes: picked.files.single.bytes!,
                        fileName: picked.files.single.name,
                      );
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(url != null ? 'Photo added to passport' : 'Upload failed')),
                        );
                      }
                    },
                    icon: const Icon(Icons.add_a_photo, size: 18),
                    label: const Text('Add photo'),
                  ),
                ],
              ),
              if (passport != null) ...[
                const SizedBox(height: 8),
                Text(
                  [
                    if (passport.faceShape != null) 'Face: ${passport.faceShape}',
                    if (passport.hairType != null) 'Hair: ${passport.hairType}',
                    if (passport.preferredStyle != null) 'Prefers: ${passport.preferredStyle}',
                    if (passport.maintenanceLevel != null) 'Maintain: ${passport.maintenanceLevel}',
                  ].where((s) => s.isNotEmpty).join(' · '),
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                if (passport.recommendations.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Text('AI style matches', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 72,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: passport.recommendations.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) {
                        final r = passport.recommendations[i];
                        return Container(
                          width: 180,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: KemekemColors.goldBright.withValues(alpha: 0.4)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${r.styleName} · ${r.matchPercentage}%',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                              Text(r.reasons.isNotEmpty ? r.reasons.first : r.description,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
              const Divider(),
              Expanded(
                child: history.isEmpty
                    ? const Center(child: Text('No haircut history yet.'))
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: history.length,
                        itemBuilder: (_, index) {
                          final h = history[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(h.serviceName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                  Text(
                                    'Sides: ${h.guardSides} • Neckline: ${h.neckline}${h.beardNotes.isNotEmpty ? ' • ${h.beardNotes}' : ''}',
                                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                                  ),
                                  if (h.photoUrls.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      height: 80,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: h.photoUrls.length,
                                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                                        itemBuilder: (_, i) => ClipRRect(
                                          borderRadius: BorderRadius.circular(8),
                                          child: Image.network(
                                            h.photoUrls[i],
                                            width: 80,
                                            height: 80,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) => Container(
                                              width: 80,
                                              height: 80,
                                              color: Colors.black26,
                                              child: const Icon(Icons.broken_image, color: Colors.grey),
                                            ),
                                          ),
                                        ),
                                      ),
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
          ),
        ),
      ),
    );
  }

  int? _myQueuePosition() {
    if (_myQueueItem == null || _liveShop == null) return null;
    final waiting = _liveShop!.queue
        .where((q) => q.status == 'WAITING' || q.status == 'NOTIFIED')
        .toList();
    final idx = waiting.indexWhere((q) => q.id == _myQueueItem!.id);
    return idx >= 0 ? idx + 1 : null;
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

  Future<void> _payDepositForAppointment(AppointmentSummary appt) async {
    final email = context.read<AuthState>().session?.email ?? '';
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in with email to pay deposit')),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Opening payment…')),
    );

    final status = await DepositPaymentService.payDepositAndPoll(
      appointmentId: appt.id,
      customerEmail: email,
    );

    if (!mounted) return;
    if (status == null) {
      _showManualPaymentModal();
      return;
    }


    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          status.depositPaid || status.status == 'BOOKED'
              ? 'Deposit confirmed — booking is active'
              : 'Payment pending — tap Check status to refresh',
        ),
      ),
    );
    _loadData();
  }

  Future<void> _showPaymentStatus(AppointmentSummary appt) async {
    final status = await ApiService.getBookingStatus(appt.id);
    if (!mounted) return;
    if (status == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not load payment status')),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(appt.serviceName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Text('Status: ${status.status}', style: const TextStyle(color: Colors.amber)),
            Text('Deposit: ${status.depositPaid ? 'Paid' : 'Due'} (${status.depositEtb.toStringAsFixed(0)} ETB)', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            if (status.needsDepositPayment)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _payDepositForAppointment(appt);
                  },
                  child: const Text('Pay deposit'),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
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
    );
  }

  void _openBranchReviews(DiscoveryBranch branch) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => BranchReviewsScreen(branchId: branch.id, branchName: branch.name)),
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
    AppointmentSummary? pendingReviewAppt = _reviewableAppointments.isNotEmpty ? _reviewableAppointments.first : null;

    if (hasPhone && pendingDepositAppt == null && pendingReviewAppt == null) {
      return null;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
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
                        Text('Complete profile required', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black)),
                        Text('Link phone & name for 1-tap bookings', style: TextStyle(color: Colors.black54, fontSize: 12)),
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
                    decoration: BoxDecoration(
                      color: KemekemColors.goldBright,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.payment_rounded, color: Colors.black, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pay deposit due · ${pendingDepositAppt.servicePriceEtb.toStringAsFixed(0)} ETB', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                        Text('${pendingDepositAppt.serviceName} with ${pendingDepositAppt.barberName ?? "barber"}', style: const TextStyle(color: KemekemColors.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                  const KBadge(label: 'PAY DEPOSIT', color: KemekemColors.goldBright),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (pendingReviewAppt != null) ...[
            KBentoTile(
              onTap: () => _openReview(pendingReviewAppt),
              padding: const EdgeInsets.all(16),

              child: Row(
                children: [
                  const Icon(Icons.rate_review_outlined, color: KemekemColors.goldBright, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Rate cut with ${pendingReviewAppt.barberName ?? "your barber"}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.white)),
                        Text('${pendingReviewAppt.serviceName} · Tap to leave feedback', style: const TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  const Icon(Icons.star_rounded, color: KemekemColors.goldBright, size: 20),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }


  Widget _buildNearbySection(AppLocalizations l10n, AppBranchState branchState) {

    void openMap() => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiscoveryHubScreen(initialTab: 0)));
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
          onAction: selectedBranch != null ? () => _openBranchReviews(selectedBranch!) : openMap,
        ),
        const SizedBox(height: 12),
        if (_discoveryBranches.isEmpty)
          KBentoTile(
            onTap: openMap,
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
                  child: const Icon(Icons.map_rounded, color: KemekemColors.goldBright),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Explore on the map', style: kemekemDisplay(context, size: 16)),
                      const Text('Find Kemekem shops near you', style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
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
                final selected = branch.id == branchState.selectedBranchId;
                return PremiumShopCard(
                  index: index,
                  name: branch.name,
                  area: branch.area,
                  barberCount: branch.barberCount,
                  distance: branch.distanceKm > 0 ? '${branch.distanceKm.toStringAsFixed(1)} km' : branch.locationCity,
                  selected: selected,
                  onTap: () => branchState.selectBranch(branch.id),
                  onBook: _openBooking,
                  onReviews: () => _openBranchReviews(branch),
                );
              },
            ),
          ),
      ],
    );
  }


  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final branchState = context.watch<AppBranchState>();
    final session = context.watch<AuthState>().session;
    final profileState = context.watch<CustomerProfileState>();
    final name = customerDisplayName(session, profileState);
    final waitingCount = _liveShop?.waitingCount ?? 0;
    final position = _myQueuePosition();
    final today = DateFormat('EEEE, MMM d').format(DateTime.now());

    final lastVisit = _reviewableAppointments.isNotEmpty ? _reviewableAppointments.first : null;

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
      body: _loading
          ? const Padding(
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
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.cloud_off_rounded, size: 56, color: KemekemColors.textMuted),
                        const SizedBox(height: 16),
                        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: KemekemColors.textSecondary)),
                        const SizedBox(height: 20),
                        KPrimaryButton(label: 'Retry', inverted: true, onPressed: _loadData),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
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
                                              color: KemekemColors.goldBright,
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: const Icon(Icons.content_cut_rounded, color: Colors.black, size: 20),
                                          ),
                                          const SizedBox(width: 10),
                                          const Text('KEMEKEM', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, fontSize: 15, color: KemekemColors.goldBright)),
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
                                                context.watch<AppLocaleState>().isAmharic ? 'EN' : 'አማ',
                                                style: const TextStyle(fontWeight: FontWeight.bold, color: KemekemColors.goldBright, fontSize: 13),
                                              ),
                                              tooltip: l10n.languageToggle,
                                              onPressed: () => context.read<AppLocaleState>().toggleLocale(),
                                            ),
                                            IconButton(icon: const Icon(Icons.person_outline_rounded, size: 20), onPressed: _openProfile),
                                            IconButton(icon: const Icon(Icons.history_rounded, size: 20), onPressed: _showHaircutPassport),
                                            IconButton(icon: const Icon(Icons.notifications_none_rounded, size: 20), onPressed: _showNotifications),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 28),
                                  Text('Hey, $name', style: kemekemDisplay(context, size: 34)),
                                  Text(today, style: const TextStyle(color: KemekemColors.textSecondary, fontSize: 15)),
                                  const SizedBox(height: 22),
                                  KSearchBar(
                                    hint: 'Search barbershops, areas…',
                                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiscoveryHubScreen(initialTab: 1))),
                                  ),
                                  if (_waitlistOffers.isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    ..._waitlistOffers.map((offer) => Padding(
                                          padding: const EdgeInsets.only(bottom: 10),
                                          child: KBentoTile(
                                            gradient: KemekemGradients.shop(2),
                                            padding: const EdgeInsets.all(16),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    const Icon(Icons.bolt_rounded, color: KemekemColors.goldBright),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        'Waitlist slot open!',
                                                        style: kemekemDisplay(context, size: 16),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  '${offer.serviceName} with ${offer.barberName}',
                                                  style: const TextStyle(color: KemekemColors.textSecondary, fontSize: 13),
                                                ),
                                                Text(
                                                  DateFormat('EEE, MMM d • HH:mm').format(offer.offeredStartTime),
                                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                                                ),
                                                if (offer.depositEtb > 0)
                                                  Text(
                                                    'Deposit: ${offer.depositEtb.toStringAsFixed(0)} ETB',
                                                    style: kemekemLabel(color: KemekemColors.goldBright),
                                                  ),
                                                const SizedBox(height: 12),
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: OutlinedButton(
                                                        onPressed: () => _declineWaitlistOffer(offer),
                                                        child: const Text('Decline'),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      child: ElevatedButton(
                                                        style: ElevatedButton.styleFrom(
                                                          backgroundColor: KemekemColors.goldBright,
                                                          foregroundColor: Colors.black,
                                                        ),
                                                        onPressed: () => _acceptWaitlistOffer(offer),
                                                        child: const Text('Accept & book'),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        )),
                                  ],
                                  if (_buildRequiredActionsSection(session, profileState) != null) ...[
                                    _buildRequiredActionsSection(session, profileState)!,
                                  ],
                                  const SizedBox(height: 22),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                                    children: [
                                      KQuickAction(icon: Icons.calendar_month_rounded, label: 'Book', highlight: true, onTap: () => _openBooking()),
                                      KQuickAction(
                                        icon: Icons.groups_rounded,
                                        label: _myQueueItem != null ? 'In queue' : 'Queue',
                                        onTap: _myQueueItem != null ? _leaveQueue : _joinQueue,
                                      ),
                                      KQuickAction(icon: Icons.badge_rounded, label: 'Passport', onTap: _showHaircutPassport),
                                      KQuickAction(
                                        icon: Icons.explore_rounded,
                                        label: 'Explore',
                                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DiscoveryHubScreen(initialTab: 0))),
                                      ),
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
                        sliver: SliverToBoxAdapter(child: _buildBentoDashboard(l10n, position, waitingCount)),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildBentoDashboard(AppLocalizations l10n, int? position, int waitingCount) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loyalty != null)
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
                          label: _loyaltyAccounts.length > 1 ? '${_loyalty!.vipTier} • ${_loyaltyAccounts.length} barbers' : _loyalty!.vipTier,
                          compact: true,
                        ),
                      ],
                    ),
                  ),
                ),
              if (_loyalty != null) const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: _buildQueueBento(position, waitingCount),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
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
              if (_reviewableAppointments.isNotEmpty) ...[
                const SizedBox(width: 12),
                Expanded(child: _buildReviewBento()),
              ],
            ],
          ),
        ),
        if (_qrBranch != null) ...[const SizedBox(height: 12), _buildQrBento(l10n)],
        const SizedBox(height: 80),
      ],
    );
  }

  Widget _buildUpcomingBento() {
    final booked = _upcomingAppointments
        .where((a) => a.status == 'BOOKED' || a.status == 'PENDING_PAYMENT')
        .take(3)
        .toList();
    final active = _upcomingAppointments
        .where((a) => a.status == 'ARRIVED' || a.status == 'IN_SERVICE')
        .take(2)
        .toList();

    return KBentoTile(
      light: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (booked.isNotEmpty) ...[
            Text('UPCOMING', style: kemekemLabel(color: Colors.black45)),
            const SizedBox(height: 10),
            ...booked.map((appt) => _buildAppointmentRow(appt, canCancel: true)),
          ],
          if (active.isNotEmpty) ...[
            if (booked.isNotEmpty) const SizedBox(height: 12),
            Text('IN PROGRESS', style: kemekemLabel(color: Colors.black45)),
            const SizedBox(height: 10),
            ...active.map((appt) => _buildAppointmentRow(appt, canCancel: false)),
          ],
        ],
      ),
    );
  }

  Widget _buildAppointmentRow(AppointmentSummary appt, {required bool canCancel}) {
    final pendingPayment = appt.status == 'PENDING_PAYMENT';
    final scheduledStr = appt.startTime != null ? DateFormat('EEE HH:mm').format(appt.startTime!) : appt.status;
    final estimatedStr = appt.estimatedStart != null ? DateFormat('HH:mm').format(appt.estimatedStart!) : null;
    final isLate = appt.delayMinutes >= 10;
    final isEarly = appt.delayMinutes <= -10;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(appt.serviceName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black)),
                ),
                if (isLate)
                  KBadge(label: 'Late +${appt.delayMinutes}m', color: Colors.orange, compact: true)
                else if (isEarly)
                  KBadge(label: 'Early ${appt.delayMinutes}m', color: KemekemColors.success, compact: true)
                else
                  const KBadge(label: 'On time', color: KemekemColors.success, compact: true),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${appt.barberName ?? "Barber"} • Scheduled: $scheduledStr',
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
            if (estimatedStr != null && estimatedStr != (appt.startTime != null ? DateFormat('HH:mm').format(appt.startTime!) : ''))
              Text(
                'Est. Start: $estimatedStr ${appt.statusDetail != null ? "• ${appt.statusDetail}" : ""}',
                style: TextStyle(
                  color: isLate ? Colors.deepOrange : KemekemColors.goldBright,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (pendingPayment) ...[
                  TextButton(
                    onPressed: () => _showPaymentStatus(appt),
                    child: const Text('Status', style: TextStyle(color: Colors.black87, fontSize: 12)),
                  ),
                  TextButton(
                    onPressed: () => _payDepositForAppointment(appt),
                    child: const Text('Pay Deposit', style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ] else if (canCancel)
                  TextButton(
                    onPressed: () => _cancelAppointment(appt),
                    child: const Text('Cancel booking', style: TextStyle(color: KemekemColors.error, fontSize: 12)),
                  )
                else ...[
                  TextButton.icon(
                    onPressed: _showManualPaymentModal,
                    icon: const Icon(Icons.receipt_long_rounded, size: 16, color: KemekemColors.goldBright),
                    label: const Text('Pay Post-Service / Receipt', style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                ],
              ],
            ),

          ],
        ),
      ),
    );
  }


  Widget _buildQueueBento(int? position, int waitingCount) {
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
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(shape: BoxShape.circle, color: _wsConnected ? KemekemColors.success : Colors.orange),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_myQueueItem == null || position == null) ...[
            Text('~${waitingCount * 15} min', style: kemekemDisplay(context, size: 26, color: Colors.black)),
            Text('$waitingCount ahead', style: const TextStyle(color: Colors.black54, fontSize: 12)),
          ] else ...[
            Text('#$position', style: kemekemDisplay(context, size: 32, color: Colors.black)),
            Text('~${_myQueueItem!.estimatedWaitMinutes} min left', style: const TextStyle(color: Colors.black54, fontSize: 12)),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _leaveQueue,
              icon: const Icon(Icons.exit_to_app, size: 16, color: KemekemColors.error),
              label: const Text('Leave queue', style: TextStyle(color: KemekemColors.error, fontSize: 12)),
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMembershipBento() {
    final membership = _membership;
    return KBentoTile(
      onTap: membership != null ? _renewMembership : _showMembershipPlans,
      child: membership == null
          ? const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.workspace_premium_rounded, color: KemekemColors.gold, size: 28),
                SizedBox(height: 8),
                Text('Membership', style: TextStyle(fontWeight: FontWeight.w700)),
                Text('VIP plans', style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                KBadge(label: membership.planName.toUpperCase(), compact: true),
                const SizedBox(height: 8),
                Text('${membership.remainingHaircuts} cuts left', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
              ],
            ),
    );
  }

  Widget _buildReviewBento() {
    final next = _reviewableAppointments.first;
    return KBentoTile(
      gradient: const LinearGradient(colors: [Color(0xFF2A1F0A), Color(0xFF141414)]),
      onTap: () => _openReview(next),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.star_rounded, color: KemekemColors.goldBright, size: 24),
          const SizedBox(height: 6),
          const Text('Rate visit', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text(next.serviceName, style: const TextStyle(color: KemekemColors.textMuted, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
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
            child: QrImageView(data: qr.qrBookingUrl, version: QrVersions.auto, size: 64, backgroundColor: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.branchQr.toUpperCase(), style: kemekemLabel(color: Colors.black45, spacing: 1)),
                Text(qr.name, style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black)),
                Text('Scan to book · ${qr.area}', style: const TextStyle(color: Colors.black54, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

}
