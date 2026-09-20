import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/customer_guard.dart';
import '../../core/services/customer_profile_state.dart';
import '../../core/services/session_helpers.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';

/// Statuses for which a Telebirr / CBE Birr reference can be submitted.
const _payableStatuses = {'PENDING_PAYMENT', 'BOOKED', 'ARRIVED', 'IN_SERVICE', 'COMPLETED'};

/// Appointments the customer could be paying for, most urgent first.
List<AppointmentSummary> payableAppointments(Iterable<AppointmentSummary> all) {
  final seen = <String>{};
  final out = <AppointmentSummary>[];
  for (final a in all) {
    if (a.id.isEmpty || !seen.add(a.id)) continue;
    if (!_payableStatuses.contains(a.status)) continue;
    if (a.servicePriceEtb <= 0) continue;
    out.add(a);
  }
  int rank(String s) {
    switch (s) {
      case 'PENDING_PAYMENT':
        return 0;
      case 'IN_SERVICE':
        return 1;
      case 'ARRIVED':
        return 2;
      case 'COMPLETED':
        return 3;
      default:
        return 4;
    }
  }

  out.sort((a, b) => rank(a.status).compareTo(rank(b.status)));
  return out;
}

/// Bottom sheet for submitting a Telebirr / CBE Birr transaction reference.
///
/// Returns the created submission, or null if dismissed. The amount is derived from the
/// chosen appointment (deposit if one is still due, otherwise the service price).
Future<ManualPaymentSubmission?> showManualPaymentSheet(
  BuildContext context, {
  required List<AppointmentSummary> candidates,
  AppointmentSummary? preselected,
}) {
  return showModalBottomSheet<ManualPaymentSubmission>(
    context: context,
    isScrollControlled: true,
    backgroundColor: KemekemColors.surfaceElevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
    builder: (_) => _ManualPaymentSheet(candidates: candidates, preselected: preselected),
  );
}

class _ManualPaymentSheet extends StatefulWidget {
  final List<AppointmentSummary> candidates;
  final AppointmentSummary? preselected;

  const _ManualPaymentSheet({required this.candidates, this.preselected});

  @override
  State<_ManualPaymentSheet> createState() => _ManualPaymentSheetState();
}

class _ManualPaymentSheetState extends State<_ManualPaymentSheet> {
  final _txRefController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  String _method = 'TELEBIRR';
  AppointmentSummary? _selected;
  double? _amount;
  String _amountLabel = 'Service price';
  bool _loadingAmount = false;
  bool _submitting = false;

  static final _txRefFormatters = <TextInputFormatter>[
    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
    LengthLimitingTextInputFormatter(20),
    TextInputFormatter.withFunction(
      (oldValue, newValue) => newValue.copyWith(text: newValue.text.toUpperCase()),
    ),
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.preselected ?? (widget.candidates.length == 1 ? widget.candidates.first : null);
    if (initial != null) _select(initial);
  }

  @override
  void dispose() {
    _txRefController.dispose();
    super.dispose();
  }

  Future<void> _select(AppointmentSummary appt) async {
    setState(() {
      _selected = appt;
      _amount = appt.servicePriceEtb;
      _amountLabel = 'Service price';
      _loadingAmount = appt.status == 'PENDING_PAYMENT';
    });
    if (appt.status != 'PENDING_PAYMENT') return;

    // A deposit may be all that is due right now — ask the server rather than guess.
    final status = await ApiService.getBookingStatus(appt.id);
    if (!mounted || _selected?.id != appt.id) return;
    setState(() {
      _loadingAmount = false;
      if (status != null && status.depositEtb > 0 && !status.depositPaid) {
        _amount = status.depositEtb;
        _amountLabel = 'Deposit due';
      }
    });
  }

  String? _validateTxRef(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'Enter the transaction reference from your receipt';
    if (v.length < 8 || v.length > 20) return 'Reference should be 8–20 letters or digits';
    if (!RegExp(r'^[A-Z0-9]+$').hasMatch(v)) return 'Use letters and digits only';
    return null;
  }

  Future<void> _submit() async {
    if (_selected == null || _amount == null || _loadingAmount) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!requireCustomerPhone(context, action: 'submit a payment')) return;

    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final txRef = _txRefController.text.trim().toUpperCase();

    setState(() => _submitting = true);
    final result = await ApiService.submitManualPayment(
      appointmentId: _selected!.id,
      customerId: customerId(session, profileState),
      senderName: customerDisplayName(session, profileState),
      senderPhone: customerPhone(session, profileState),
      paymentMethod: _method,
      transactionReference: txRef,
      amountEtb: _amount!,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (result.isSuccess && result.data != null) {
      _txRefController.clear();
      Navigator.of(context).pop(result.data);
      return;
    }
    showKemekemToast(
      context,
      title: "Couldn't submit",
      message: result.isNetworkError ? UserMessages.cannotConnect : UserMessages.friendly(result.error),
      isError: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(left: 20, right: 20, top: 12, bottom: bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: KemekemColors.border, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            Row(
              children: [
                Icon(Icons.receipt_long_rounded, color: KemekemColors.goldBright, size: 26),
                const SizedBox(width: 10),
                Expanded(child: Text('Submit payment reference', style: kemekemDisplay(context, size: 20))),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Paid by Telebirr or CBE Birr? Enter the transaction reference from your receipt and the cashier will verify it.',
              style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 18),
            if (widget.candidates.isEmpty)
              KEmptyState(
                icon: Icons.check_circle_outline_rounded,
                title: 'Nothing to pay right now',
                description:
                    'You have no bookings waiting for a payment. Book a service first, then come back here after you pay.',
                actionLabel: 'Close',
                onAction: () => Navigator.of(context).pop(),
              )
            else
              _buildForm(context),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('BOOKING', style: kemekemLabel(color: KemekemColors.textMuted)),
          const SizedBox(height: 8),
          if (widget.candidates.length == 1)
            _AppointmentTile(appt: widget.candidates.first, selected: true, locale: locale)
          else
            ...widget.candidates.asMap().entries.map(
                  (entry) => KFadeSlideIn(
                    index: entry.key,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _AppointmentTile(
                        appt: entry.value,
                        selected: _selected?.id == entry.value.id,
                        locale: locale,
                        onTap: () => _select(entry.value),
                      ),
                    ),
                  ),
                ),
          const SizedBox(height: 16),
          Text('PAID WITH', style: kemekemLabel(color: KemekemColors.textMuted)),
          const SizedBox(height: 8),
          Row(
            children: [
              KChip(
                  label: 'Telebirr',
                  selected: _method == 'TELEBIRR',
                  onTap: () => setState(() => _method = 'TELEBIRR')),
              const SizedBox(width: 8),
              KChip(
                  label: 'CBE Birr',
                  selected: _method == 'CBE_BIRR',
                  onTap: () => setState(() => _method = 'CBE_BIRR')),
            ],
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _txRefController,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: _txRefFormatters,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: _validateTxRef,
            enabled: _selected != null && !_submitting,
            style: TextStyle(color: KemekemColors.textPrimary, letterSpacing: 1.2, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              labelText: 'Transaction reference',
              hintText: 'e.g. CJ8XK2L9PQ',
              helperText: '8–20 letters or digits, as printed on your receipt',
              prefixIcon: Icon(Icons.tag_rounded, color: KemekemColors.textMuted),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: KemekemColors.bg,
              borderRadius: BorderRadius.circular(KemekemRadii.sm),
              border: Border.all(color: KemekemColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_amountLabel.toUpperCase(), style: kemekemLabel(color: KemekemColors.textMuted, size: 10)),
                      const SizedBox(height: 2),
                      Text('Amount is set by your booking',
                          style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
                    ],
                  ),
                ),
                if (_loadingAmount)
                  SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: KemekemColors.goldBright))
                else
                  Text(
                    _selected == null ? '—' : formatEtb(_amount),
                    style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w800, fontSize: 20),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: KemekemColors.goldBright,
                foregroundColor: Colors.black,
                disabledBackgroundColor: KemekemColors.goldBright.withValues(alpha: 0.35),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
              ),
              onPressed: (_selected == null || _loadingAmount || _submitting) ? null : _submit,
              icon: _submitting
                  ? const SizedBox(
                      width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(_submitting ? 'Submitting…' : 'Submit reference',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
          if (_selected == null) ...[
            const SizedBox(height: 8),
            Text('Choose the booking you paid for to continue.',
                textAlign: TextAlign.center, style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
          ],
        ],
      ),
    );
  }
}

class _AppointmentTile extends StatelessWidget {
  final AppointmentSummary appt;
  final bool selected;
  final String locale;
  final VoidCallback? onTap;

  const _AppointmentTile({required this.appt, required this.selected, required this.locale, this.onTap});

  @override
  Widget build(BuildContext context) {
    final when = appt.startTime != null
        ? DateFormat('EEE, MMM d • HH:mm', locale).format(appt.startTime!)
        : _statusLabel(appt.status);
    final content = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: selected ? KemekemColors.goldBright.withValues(alpha: 0.12) : KemekemColors.bg,
        borderRadius: BorderRadius.circular(KemekemRadii.sm),
        border:
            Border.all(color: selected ? KemekemColors.goldBright : KemekemColors.border, width: selected ? 1.5 : 1),
      ),
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
            color: selected ? KemekemColors.goldBright : KemekemColors.textMuted,
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appt.serviceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                Text(
                  '${appt.barberName ?? 'Barber'} · $when',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(formatEtb(appt.servicePriceEtb),
              style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w700, fontSize: 13)),
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(KemekemRadii.sm), child: content),
      ),
    );
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'PENDING_PAYMENT':
        return 'Awaiting deposit';
      case 'IN_SERVICE':
        return 'In the chair now';
      case 'ARRIVED':
        return 'Checked in';
      case 'COMPLETED':
        return 'Completed';
      default:
        return 'Scheduled';
    }
  }
}

/// QR receipt shown after a reference was submitted so the barber can verify in one tap.
Future<void> showPaymentReferenceReceipt(
  BuildContext context, {
  required ManualPaymentSubmission submission,
  VoidCallback? onViewPayments,
}) {
  final qrData = 'kemekem://verify-payment?txRef=${Uri.encodeComponent(submission.transactionReference)}'
      '&amount=${submission.amountEtb}&senderName=${Uri.encodeComponent(submission.senderName)}';
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: KemekemColors.surfaceElevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: KemekemColors.goldBright.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: KemekemColors.goldBright),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.qr_code_scanner_rounded, color: KemekemColors.goldBright, size: 20),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'SHOW THIS TO YOUR BARBER',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Reference submitted', textAlign: TextAlign.center, style: kemekemDisplay(ctx, size: 22)),
            const SizedBox(height: 4),
            Text(
              'The cashier will verify it shortly. Your barber can also scan this to confirm your payment in one tap.',
              style: TextStyle(color: KemekemColors.textMuted, fontSize: 13, height: 1.4),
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
              child: QrImageView(data: qrData, version: QrVersions.auto, size: 210),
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
                        Text('Transaction reference',
                            style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
                        Text(submission.transactionReference,
                            style: TextStyle(
                                color: KemekemColors.goldBright,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                letterSpacing: 1)),
                        Text('${submission.senderName} • ${formatEtb(submission.amountEtb)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy reference',
                    icon: Icon(Icons.copy_rounded, color: KemekemColors.goldBright),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: submission.transactionReference));
                      showKemekemToast(ctx, title: 'Copied', message: 'Reference copied to clipboard');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (onViewPayments != null)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: KemekemColors.goldBright,
                    side: BorderSide(color: KemekemColors.goldBright.withValues(alpha: 0.6)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                  ),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    onViewPayments();
                  },
                  icon: const Icon(Icons.fact_check_outlined, size: 18),
                  label: const Text('Track verification', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: KemekemColors.goldBright,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Done', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
