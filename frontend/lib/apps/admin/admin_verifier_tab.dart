import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_state.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/a11y.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_confirm_dialog.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';
import 'widgets/admin_states.dart';

class AdminVerifierTab extends StatefulWidget {
  const AdminVerifierTab({super.key});

  @override
  State<AdminVerifierTab> createState() => _AdminVerifierTabState();
}

class _AdminVerifierTabState extends State<AdminVerifierTab> {
  List<ManualPaymentSubmission> _pendingPayments = [];
  bool _loading = true;
  String? _error;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _busy = {};
  String? _liveAnnouncement;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final payments = await ApiService.getPendingPayments();
      if (!mounted) return;
      setState(() => _pendingPayments = payments);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = UserMessages.friendly(e.toString()));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _verifierUserId => context.read<AuthState>().session?.userId ?? '';

  void _toast(String message, {String? title, bool isError = false}) {
    if (!mounted) return;
    showKemekemToast(context, title: title, message: message, isError: isError);
  }

  String? _extractTxRef(String raw) {
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri != null) {
      final fromQuery = uri.queryParameters['txRef'] ??
          uri.queryParameters['tx_ref'] ??
          uri.queryParameters['ref'];
      if (fromQuery != null && fromQuery.isNotEmpty) return fromQuery.trim();
    }
    final regex =
        RegExp(r'(TX[A-Z0-9_-]+|[A-Za-z0-9]{6,30})', caseSensitive: false);
    final match = regex.firstMatch(raw);
    return match?.group(0)?.trim() ?? raw.trim();
  }

  Future<void> _openQrScanner() async {
    final scanned = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool handled = false;
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.7,
          child: Column(
            children: [
              AppBar(
                backgroundColor: Colors.transparent,
                title: const Text('Scan Payment Receipt QR',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close)),
                ],
              ),
              Expanded(
                child: MobileScanner(
                  onDetect: (capture) {
                    if (handled) return;
                    final val = capture.barcodes.firstOrNull?.rawValue;
                    if (val != null && val.isNotEmpty) {
                      handled = true;
                      Navigator.pop(ctx, val);
                    }
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                color: KemekemColors.surfaceElevated,
                child: Text(
                  'Point camera at customer receipt or payment QR code',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: KemekemColors.goldBright),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (scanned == null || !mounted) return;
    final txRef = _extractTxRef(scanned);
    if (txRef == null || txRef.isEmpty) {
      _toast("Couldn't read a transaction reference from that QR code.",
          isError: true);
      return;
    }

    setState(() => _searchController.text = txRef);
    _onSearchChanged(txRef);

    final payment = await ApiService.getPaymentByTxRef(txRef);
    if (!mounted) return;

    if (payment != null) {
      _showVerificationPrompt(payment);
    } else {
      _showDirectVerificationPrompt(txRef);
    }
  }

  void _showDirectVerificationPrompt(String txRef) {
    final method = (txRef.toUpperCase().contains('CBE') ||
            txRef.toUpperCase().contains('FT'))
        ? 'CBE_BIRR'
        : 'TELEBIRR';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KemekemColors.surfaceElevated,
        title: Row(
          children: [
            Icon(Icons.verified_user_rounded, color: KemekemColors.goldBright),
            SizedBox(width: 8),
            Expanded(
                child: Text('Verify Customer Receipt',
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Customer presented Telebirr / CBE Birr receipt on their phone:',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Text('TxRef: $txRef',
                style: TextStyle(
                    color: KemekemColors.goldBright,
                    fontWeight: FontWeight.bold,
                    fontSize: 15)),
            Text('Method: $method',
                style: const TextStyle(color: Colors.white, fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CANCEL', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
                backgroundColor: KemekemColors.goldBright,
                foregroundColor: Colors.black),
            onPressed: () async {
              Navigator.pop(ctx);
              final result = await ApiService.verifyPaymentByTxRef(
                transactionReference: txRef,
                verifierUserId: _verifierUserId,
                approve: true,
                notes: 'Verified directly from customer phone receipt',
              );
              if (!mounted) return;
              _toast(
                result != null
                    ? 'Telebirr/CBE payment $txRef confirmed.'
                    : "Couldn't verify this receipt.",
                title:
                    result != null ? 'Receipt verified' : 'Verification failed',
                isError: result == null,
              );
              _load();
            },
            icon: const Icon(Icons.check_circle_rounded),
            label: const Text('CONFIRM PAYMENT RECEIVED'),
          ),
        ],
      ),
    );
  }

  void _showVerificationPrompt(ManualPaymentSubmission payment) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KemekemColors.surfaceElevated,
        title: Row(
          children: [
            Icon(Icons.verified, color: KemekemColors.goldBright),
            const SizedBox(width: 8),
            Expanded(
                child: Text('Verify TxRef ${payment.transactionReference}',
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sender: ${payment.senderName}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('Method: ${payment.paymentMethod}'),
            Text('Amount: ${formatEtb(payment.amountEtb)}',
                style: TextStyle(
                    color: KemekemColors.goldBright,
                    fontWeight: FontWeight.bold)),
            Text('Phone: ${payment.senderPhone}'),
            Text('Status: ${payment.status}',
                style: const TextStyle(color: Colors.blueAccent)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _verifyPayment(payment, false);
            },
            child:
                const Text('REJECT', style: TextStyle(color: Colors.redAccent)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green, foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              _verifyPayment(payment, true);
            },
            child: const Text('APPROVE & VERIFY'),
          ),
        ],
      ),
    );
  }

  Future<void> _verifyPayment(
      ManualPaymentSubmission payment, bool approve) async {
    if (_busy.contains(payment.id)) return;
    final String notes;
    if (approve) {
      final ok = await showKConfirmDialog(
        context,
        title: 'Approve ${formatEtb(payment.amountEtb)}?',
        message:
            'Confirm that ${payment.senderName}\'s ${payment.paymentMethod} transfer '
            '(${payment.transactionReference}) has been received. The booking will be marked as paid.',
        confirmLabel: 'Approve',
        icon: Icons.verified_outlined,
      );
      if (!ok || !mounted) return;
      notes = 'Verified by staff';
    } else {
      final reason = await showRejectReasonDialog(context);
      if (reason == null || !mounted) return;
      notes = reason;
    }

    setState(() => _busy.add(payment.id));
    final result = await ApiService.verifyPayment(
      submissionId: payment.id,
      verifierUserId: _verifierUserId,
      approve: approve,
      notes: notes,
    );
    if (!mounted) return;
    setState(() => _busy.remove(payment.id));

    if (result != null) {
      final verb = approve ? 'verified' : 'rejected';
      _toast('Payment ${payment.transactionReference} $verb');
      setState(
          () => _liveAnnouncement = 'Payment from ${payment.senderName} $verb');
      _load();
    } else {
      _toast("Verification didn't go through. Please try again.",
          isError: true);
    }
  }

  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const KSkeletonScreen(rows: 4, showStats: false);
    }
    if (_error != null) {
      return AdminErrorState(message: _error!, onRetry: _load);
    }

    final filtered = _pendingPayments.where((p) {
      if (_searchQuery.isEmpty) return true;
      return p.transactionReference.toLowerCase().contains(_searchQuery) ||
          p.senderName.toLowerCase().contains(_searchQuery) ||
          p.senderPhone.contains(_searchQuery);
    }).toList();

    return KLiveAnnouncement(
      announcement: _liveAnnouncement,
      child: RefreshIndicator(
        onRefresh: _load,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_user,
                      color: KemekemColors.goldBright, size: 28),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'LEUL VERIFIER - TRANSACTION ENGINE',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KemekemColors.goldBright,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: _openQrScanner,
                    icon: const Icon(Icons.qr_code_scanner, size: 18),
                    label: const Text('Scan QR',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Scan customer QR receipts or review manual Telebirr / CBE Birr transactions.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search by TxRef, name, or phone…',
                  hintStyle: const TextStyle(color: Colors.white38),
                  prefixIcon:
                      Icon(Icons.search, color: KemekemColors.goldBright),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.clear, color: Colors.grey),
                          onPressed: () {
                            _searchController.clear();
                            _onSearchChanged('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: KemekemColors.surfaceElevated,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: filtered.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 40),
                          KEmptyState(
                            icon: _searchQuery.isEmpty
                                ? Icons.fact_check_outlined
                                : Icons.search_off,
                            title: _searchQuery.isEmpty
                                ? 'Nothing to verify'
                                : 'No matches',
                            description: _searchQuery.isEmpty
                                ? 'Manual Telebirr / CBE Birr submissions will appear here as customers send them.'
                                : 'No pending payment matches "$_searchQuery".',
                          ),
                        ],
                      )
                    : ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) => KFadeSlideIn(
                            index: index,
                            child: _buildVerificationCard(filtered[index])),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerificationCard(ManualPaymentSubmission payment) {
    final busy = _busy.contains(payment.id);
    return Card(
      color: KemekemColors.surfaceElevated,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: KemekemColors.goldBright, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    payment.senderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    payment.paymentMethod,
                    style: const TextStyle(
                        color: Colors.blueAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'TxRef: ${payment.transactionReference} • Amount: ${formatEtb(payment.amountEtb)}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: KemekemColors.goldBright,
                  fontWeight: FontWeight.bold,
                  fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text('Phone: ${payment.senderPhone}',
                style: const TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 16),
            if (busy)
              const Center(
                  child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(strokeWidth: 2)))
            else
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white),
                      onPressed: () => _verifyPayment(payment, true),
                      icon: const Icon(Icons.check_circle),
                      label: const Text('APPROVE & VERIFY'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                    ),
                    onPressed: () => _verifyPayment(payment, false),
                    icon: const Icon(Icons.cancel),
                    label: const Text('REJECT'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
