import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';

/// The customer's Telebirr / CBE Birr reference submissions and what the cashier did with them.
class CustomerPaymentsScreen extends StatefulWidget {
  /// Called when the customer wants to submit a new reference from this screen.
  final VoidCallback? onSubmitNew;

  const CustomerPaymentsScreen({super.key, this.onSubmitNew});

  @override
  State<CustomerPaymentsScreen> createState() => _CustomerPaymentsScreenState();
}

class _CustomerPaymentsScreenState extends State<CustomerPaymentsScreen> {
  List<ManualPaymentSubmission> _payments = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_payments.isEmpty) setState(() => _loading = true);
    final result = await ApiService.getMyPayments();
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (result.isSuccess) {
        final list = List<ManualPaymentSubmission>.from(result.data ?? const []);
        list.sort((a, b) {
          final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
        _payments = list;
        _error = null;
      } else {
        _error = result.isNetworkError ? UserMessages.cannotConnect : UserMessages.friendly(result.error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        title: Text('Payments', style: kemekemDisplay(context, size: 20)),
        actions: [
          if (widget.onSubmitNew != null)
            TextButton.icon(
              onPressed: widget.onSubmitNew,
              icon: Icon(Icons.add_rounded, size: 18, color: KemekemColors.goldBright),
              label:
                  Text('Submit', style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: RefreshIndicator(
        color: KemekemColors.goldBright,
        onRefresh: _load,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: const [KSkeletonList(count: 3, leadingCircle: false, trailing: true)],
      );
    }

    if (_error != null && _payments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.2),
          KEmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load payments",
            description: _error,
            actionLabel: 'Retry',
            onAction: _load,
          ),
        ],
      );
    }

    if (_payments.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(height: MediaQuery.of(context).size.height * 0.2),
          KEmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'No payments yet',
            description:
                'When you pay by Telebirr or CBE Birr, submit the transaction reference here and track its verification.',
            actionLabel: widget.onSubmitNew != null ? 'Submit a reference' : null,
            onAction: widget.onSubmitNew,
          ),
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      itemCount: _payments.length + (_error != null ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        if (_error != null && i == 0) {
          return KErrorBanner(message: _error!, onRetry: _load);
        }
        final p = _payments[_error != null ? i - 1 : i];
        return KFadeSlideIn(index: _error != null ? i - 1 : i, child: PaymentSubmissionCard(payment: p));
      },
    );
  }
}

/// One submission with its verification status. Also used on the home screen preview.
class PaymentSubmissionCard extends StatelessWidget {
  final ManualPaymentSubmission payment;

  const PaymentSubmissionCard({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final created =
        payment.createdAt != null ? DateFormat('EEE, MMM d • HH:mm', locale).format(payment.createdAt!) : null;
    final apptStart = payment.appointmentStart != null
        ? DateFormat('EEE, MMM d • HH:mm', locale).format(payment.appointmentStart!)
        : null;
    final service = payment.serviceName?.isNotEmpty == true ? payment.serviceName! : 'Payment';

    return KBentoTile(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(service,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    if (apptStart != null)
                      Text(apptStart, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              PaymentStatusChip(payment: payment),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_methodLabel(payment.paymentMethod)} · ${payment.transactionReference}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: KemekemColors.textPrimary, fontSize: 13, fontWeight: FontWeight.w600)),
                    if (created != null)
                      Text('Submitted $created', style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
                  ],
                ),
              ),
              Text(formatEtb(payment.amountEtb),
                  style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w800, fontSize: 15)),
            ],
          ),
          if (payment.isRejected && (payment.verifierNotes?.trim().isNotEmpty ?? false)) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KemekemColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: KemekemColors.error.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('REASON', style: kemekemLabel(color: KemekemColors.error, size: 10)),
                  const SizedBox(height: 4),
                  Text(payment.verifierNotes!.trim(),
                      style: TextStyle(color: KemekemColors.textPrimary, fontSize: 13, height: 1.35)),
                ],
              ),
            ),
          ] else if (payment.isPending) ...[
            const SizedBox(height: 10),
            Text('The cashier will verify this shortly. You will see the result here.',
                style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  static String _methodLabel(String method) {
    switch (method.toUpperCase()) {
      case 'TELEBIRR':
        return 'Telebirr';
      case 'CBE_BIRR':
        return 'CBE Birr';
      case 'CASH':
        return 'Cash';
      case 'CHAPA':
        return 'Chapa';
      default:
        return method;
    }
  }
}

class PaymentStatusChip extends StatelessWidget {
  final ManualPaymentSubmission payment;

  const PaymentStatusChip({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    final String status;
    final Widget badge;
    if (payment.isVerified) {
      status = 'VERIFIED';
      badge = KBadge(label: status, color: KemekemColors.success);
    } else if (payment.isRejected) {
      status = 'REJECTED';
      badge = KBadge(label: status, color: KemekemColors.error);
    } else {
      status = 'PENDING';
      badge = KBadge(label: status, color: KemekemColors.goldBright);
    }
    return KCrossFade(value: status, child: badge);
  }
}
