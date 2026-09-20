import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../core/config/app_config.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_state.dart';
import '../../core/widgets/k_widgets.dart';


class AdminVerifierTab extends StatefulWidget {
  const AdminVerifierTab({super.key});

  @override
  State<AdminVerifierTab> createState() => _AdminVerifierTabState();
}

class _AdminVerifierTabState extends State<AdminVerifierTab> {
  List<ManualPaymentSubmission> _pendingPayments = [];
  bool _loading = true;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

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
    setState(() => _loading = true);
    final payments = await ApiService.getPendingPayments();
    if (!mounted) return;
    setState(() {
      _pendingPayments = payments;
      _loading = false;
    });
  }

  String? _extractTxRef(String raw) {
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri != null) {
      final fromQuery = uri.queryParameters['txRef'] ?? uri.queryParameters['tx_ref'] ?? uri.queryParameters['ref'];
      if (fromQuery != null && fromQuery.isNotEmpty) return fromQuery.trim();
    }
    final regex = RegExp(r'(TX[A-Z0-9_-]+|[A-Za-z0-9]{6,30})', caseSensitive: false);
    final match = regex.firstMatch(raw);
    return match?.group(0)?.trim() ?? raw.trim();
  }

  Future<void> _openQrScanner() async {
    final scanned = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.black,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool handled = false;
        return SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.7,
          child: Column(
            children: [
              AppBar(
                backgroundColor: Colors.transparent,
                title: const Text('Scan Payment Receipt QR'),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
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
                color: const Color(0xFF1E1E1E),
                child: const Text(
                  'Point camera at customer receipt or payment QR code',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.amber),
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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read transaction reference from QR')),
      );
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
    String method = (txRef.toUpperCase().contains('CBE') || txRef.toUpperCase().contains('FT')) ? 'CBE_BIRR' : 'TELEBIRR';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: const Row(
          children: [
            Icon(Icons.verified_user_rounded, color: Colors.amber),
            SizedBox(width: 8),
            Text('Verify Customer Receipt'),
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
            Text('TxRef: $txRef', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 15)),
            Text('Method: $method', style: const TextStyle(color: Colors.white, fontSize: 13)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('CANCEL', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
            onPressed: () async {
              Navigator.pop(ctx);
              final verifierUserId = context.read<AuthState>().session?.userId ?? AppConfig.adminUserId;
              final result = await ApiService.verifyPaymentByTxRef(
                transactionReference: txRef,
                verifierUserId: verifierUserId,
                approve: true,
                notes: 'Verified directly from customer phone receipt',
              );

              if (!mounted) return;
              showKemekemToast(
                context,
                title: 'Receipt Verified',
                message: result != null ? 'Telebirr/CBE payment $txRef confirmed!' : 'Failed to verify receipt.',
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
        backgroundColor: const Color(0xFF1E1E1E),
        title: Row(
          children: [
            const Icon(Icons.verified, color: Colors.amber),
            const SizedBox(width: 8),
            Text('Verify TxRef ${payment.transactionReference}'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sender: ${payment.senderName}', style: const TextStyle(fontWeight: FontWeight.bold)),
            Text('Method: ${payment.paymentMethod}'),
            Text('Amount: ${payment.amountEtb.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
            Text('Phone: ${payment.senderPhone}'),
            Text('Status: ${payment.status}', style: const TextStyle(color: Colors.blueAccent)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _verifyPayment(payment, false);
            },
            child: const Text('REJECT', style: TextStyle(color: Colors.redAccent)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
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

  Future<void> _verifyPayment(ManualPaymentSubmission payment, bool approve) async {
    final verifierUserId = context.read<AuthState>().session?.userId ?? AppConfig.adminUserId;
    final result = await ApiService.verifyPayment(
      submissionId: payment.id,
      verifierUserId: verifierUserId,
      approve: approve,
      notes: approve ? 'Verified by staff' : 'Rejected by staff',
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result != null
              ? 'Payment ${payment.transactionReference} ${approve ? "VERIFIED" : "REJECTED"}'
              : 'Verification failed',
        ),
      ),
    );
    _load();
  }

  void _onSearchChanged(String query) {
    setState(() => _searchQuery = query.trim().toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    final filtered = _pendingPayments.where((p) {
      if (_searchQuery.isEmpty) return true;
      return p.transactionReference.toLowerCase().contains(_searchQuery) ||
          p.senderName.toLowerCase().contains(_searchQuery) ||
          p.senderPhone.contains(_searchQuery);
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.verified_user, color: Colors.amber, size: 28),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'LEUL VERIFIER - TRANSACTION ENGINE',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _openQrScanner,
                  icon: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('Scan QR', style: TextStyle(fontWeight: FontWeight.bold)),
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
                prefixIcon: const Icon(Icons.search, color: Colors.amber),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, color: Colors.grey),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFF1E1E1E),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: filtered.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 80),
                        Center(child: Text('No matching pending payments', style: TextStyle(color: Colors.grey))),
                      ],
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) => _buildVerificationCard(filtered[index]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificationCard(ManualPaymentSubmission payment) {
    return Card(
      color: const Color(0xFF1E1E1E),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Colors.amber, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  payment.senderName,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    payment.paymentMethod,
                    style: const TextStyle(color: Colors.blueAccent, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'TxRef: ${payment.transactionReference} • Amount: ${payment.amountEtb.toStringAsFixed(0)} ETB',
              style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text('Phone: ${payment.senderPhone}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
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
