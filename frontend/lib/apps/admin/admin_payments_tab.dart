import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_state.dart';

/// Manual payment review and Chapa transaction refunds.
class AdminPaymentsTab extends StatefulWidget {
  const AdminPaymentsTab({super.key});

  @override
  State<AdminPaymentsTab> createState() => _AdminPaymentsTabState();
}

class _AdminPaymentsTabState extends State<AdminPaymentsTab> {
  List<ManualPaymentSubmission> _payments = [];
  List<PaymentTransactionSummary> _transactions = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getPendingPayments(),
      AdminApi.listPaymentTransactions(),
    ]);
    if (!mounted) return;
    setState(() {
      _payments = results[0] as List<ManualPaymentSubmission>;
      _transactions = results[1] as List<PaymentTransactionSummary>;
      _loading = false;
    });
  }

  Future<void> _refund(PaymentTransactionSummary tx) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Refund payment?'),
        content: Text('Refund ${tx.amountEtb.toStringAsFixed(0)} ETB (${tx.txRef})?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Refund')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final result = await AdminApi.refundPayment(tx.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Payment refunded' : (result.error ?? 'Refund failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _verify(ManualPaymentSubmission payment, bool approve) async {
    final verifierUserId = context.read<AuthState>().session?.userId ?? '';
    if (verifierUserId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Missing verifier session')),
      );
      return;
    }
    final result = await ApiService.verifyPayment(
      submissionId: payment.id,
      verifierUserId: verifierUserId,
      approve: approve,
      notes: approve ? 'Verified at desk' : 'Rejected at desk',
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result != null
              ? '${payment.transactionReference} ${approve ? 'approved' : 'rejected'}'
              : 'Verification failed',
        ),
      ),
    );
    if (result != null) _load();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthState>().session;
    final access = session?.access;
    final canVerify = access?.canVerifyPayments == true;
    final canRefund = access?.canRefundPayments == true;

    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const Text('Pending manual payments', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
          const SizedBox(height: 8),
          if (_payments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No pending manual payments', style: TextStyle(color: Colors.grey)),
            )
          else
            ..._payments.map(
              (payment) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(payment.senderName),
                        subtitle: Text(
                          '${payment.paymentMethod} • ${payment.transactionReference} • ${payment.amountEtb.toStringAsFixed(0)} ETB',
                        ),
                        trailing: Text(
                          payment.status,
                          style: const TextStyle(color: Colors.orange, fontSize: 12),
                        ),
                      ),
                      if (canVerify)
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _verify(payment, false),
                                child: const Text('Reject'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _verify(payment, true),
                                child: const Text('Approve'),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 24),
          const Text('Online transactions', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
          const SizedBox(height: 8),
          if (_transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No payment transactions yet', style: TextStyle(color: Colors.grey)),
            )
          else
            ..._transactions.map(
              (tx) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text('${tx.provider} • ${tx.amountEtb.toStringAsFixed(0)} ETB'),
                  subtitle: Text('${tx.txRef}\n${tx.status}${tx.createdAt != null ? ' • ${tx.createdAt!.toLocal()}' : ''}'),
                  isThreeLine: true,
                  trailing: tx.canRefund && canRefund
                      ? TextButton(onPressed: () => _refund(tx), child: const Text('Refund'))
                      : Text(tx.status, style: TextStyle(color: tx.status == 'REFUNDED' ? Colors.grey : Colors.greenAccent, fontSize: 12)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
