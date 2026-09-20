import 'package:flutter/material.dart';

import '../../core/services/deposit_payment_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/a11y.dart';
import '../../core/widgets/motion.dart';

/// Opens Chapa for the deposit and shows a blocking "checking payment" modal while we poll.
///
/// The customer can cancel the wait at any time (the slot stays reserved) and retry when
/// the poll times out. Returns the final [DepositPollResult]; `null` only if the dialog was
/// dismissed in a way that produced no result (should not happen).
Future<DepositPollResult?> runDepositCheckout(
  BuildContext context, {
  required String appointmentId,
  required String customerEmail,
}) {
  return showDialog<DepositPollResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DepositCheckoutDialog(appointmentId: appointmentId, customerEmail: customerEmail),
  );
}

class _DepositCheckoutDialog extends StatefulWidget {
  final String appointmentId;
  final String customerEmail;

  const _DepositCheckoutDialog({required this.appointmentId, required this.customerEmail});

  @override
  State<_DepositCheckoutDialog> createState() => _DepositCheckoutDialogState();
}

class _DepositCheckoutDialogState extends State<_DepositCheckoutDialog> {
  DepositPollToken _token = DepositPollToken();
  bool _polling = true;
  bool _timedOut = false;
  bool _failed = false;
  DepositPollResult? _last;

  @override
  void initState() {
    super.initState();
    _start(reuseCheckout: false);
  }

  @override
  void dispose() {
    _token.cancel();
    super.dispose();
  }

  Future<void> _start({required bool reuseCheckout}) async {
    _token = DepositPollToken();
    setState(() {
      _polling = true;
      _timedOut = false;
      _failed = false;
    });

    final result = await DepositPaymentService.payDepositAndPoll(
      appointmentId: widget.appointmentId,
      customerEmail: widget.customerEmail,
      token: _token,
      reuseCheckout: reuseCheckout,
    );
    if (!mounted) return;
    _last = result;

    switch (result.outcome) {
      case DepositOutcome.paid:
      case DepositOutcome.cancelled:
        Navigator.of(context).pop(result);
        return;
      case DepositOutcome.pending:
        setState(() {
          _polling = false;
          _timedOut = true;
        });
        return;
      case DepositOutcome.failed:
        setState(() {
          _polling = false;
          _failed = true;
        });
        return;
    }
  }

  void _cancel() {
    _token.cancel();
    Navigator.of(context).pop(_last?.status != null
        ? DepositPollResult(DepositOutcome.cancelled, _last!.status)
        : const DepositPollResult(DepositOutcome.cancelled));
  }

  @override
  Widget build(BuildContext context) {
    final String title;
    final String body;
    if (_failed) {
      title = "Couldn't start payment";
      body =
          'We could not open Chapa checkout. Your slot is still reserved — try again or pay later from your bookings.';
    } else if (_timedOut) {
      title = 'Still waiting for payment';
      body =
          "We haven't seen your deposit yet. If you already paid, tap Check again. Otherwise you can pay later from your bookings.";
    } else {
      title = 'Complete the payment in Chapa';
      body = 'Finish the deposit in the Chapa page we opened. We are checking for your payment…';
    }

    return PopScope(
      canPop: false,
      child: AlertDialog(
        backgroundColor: KemekemColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: KLiveAnnouncement(
          announcement: _failed || _timedOut ? title : null,
          child: KCrossFade(
            value: title,
            child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KCrossFade(
              value: body,
              child: Text(body, style: TextStyle(color: KemekemColors.textSecondary, height: 1.4)),
            ),
            if (_polling) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: KemekemColors.goldBright)),
                  const SizedBox(width: 12),
                  Text('Checking payment status', style: TextStyle(color: KemekemColors.textMuted, fontSize: 13)),
                ],
              ),
            ],
          ],
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: [
          TextButton(
            onPressed: _cancel,
            style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
            child: Text(_polling ? 'Cancel' : 'Pay later', style: const TextStyle(color: Colors.white70)),
          ),
          if (_timedOut)
            FilledButton(
              onPressed: () => _start(reuseCheckout: true),
              style: FilledButton.styleFrom(
                backgroundColor: KemekemColors.goldBright,
                foregroundColor: Colors.black,
                minimumSize: const Size(96, 44),
              ),
              child: const Text('Check again', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          if (_failed)
            FilledButton(
              onPressed: () => _start(reuseCheckout: false),
              style: FilledButton.styleFrom(
                backgroundColor: KemekemColors.goldBright,
                foregroundColor: Colors.black,
                minimumSize: const Size(96, 44),
              ),
              child: const Text('Retry', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}
