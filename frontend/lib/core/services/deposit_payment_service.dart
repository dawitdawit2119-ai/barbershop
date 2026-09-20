import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import 'api_service.dart';

/// How a deposit checkout attempt ended.
enum DepositOutcome {
  /// The backend confirmed the deposit is paid (or the appointment no longer needs payment).
  paid,

  /// The customer explicitly cancelled while waiting; the slot itself is unaffected.
  cancelled,

  /// Polling ran out without a confirmed payment. The customer can check again.
  pending,

  /// Checkout could not be started (e.g. Chapa unreachable) before any polling happened.
  failed,
}

class DepositPollResult {
  final DepositOutcome outcome;
  final BookingConfirmation? status;

  const DepositPollResult(this.outcome, [this.status]);

  bool get isPaid => outcome == DepositOutcome.paid;
  bool get isCancelled => outcome == DepositOutcome.cancelled;
  bool get isPending => outcome == DepositOutcome.pending;
  bool get isFailed => outcome == DepositOutcome.failed;
}

/// Lets a caller cancel an in-flight [DepositPaymentService.payDepositAndPoll] poll loop.
/// Create one per checkout attempt; call [cancel] to stop polling early (e.g. the user tapped
/// "Cancel" in the waiting dialog). The reserved slot is never touched by cancelling — this
/// only stops the client from asking the server for status updates.
class DepositPollToken {
  bool _cancelled = false;

  void cancel() => _cancelled = true;

  bool get isCancelled => _cancelled;
}

class DepositPaymentService {
  static Future<void> launchExternalUrl(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// Starts (or resumes) a Chapa deposit checkout and polls for confirmation.
  ///
  /// Pass a [token] so the caller can cancel the wait; check [token.isCancelled] is implicit —
  /// this method checks it between polls and returns [DepositOutcome.cancelled] promptly.
  /// Set [reuseCheckout] to skip re-launching the external browser tab when the caller is just
  /// resuming polling after a timeout ("Check again") rather than starting a fresh attempt.
  static Future<DepositPollResult> payDepositAndPoll({
    required String appointmentId,
    required String customerEmail,
    DepositPollToken? token,
    bool reuseCheckout = false,
    int maxAttempts = 30,
    Duration interval = const Duration(seconds: 2),
  }) async {
    final pollToken = token ?? DepositPollToken();

    if (!reuseCheckout) {
      final payment = await ApiService.initiateDeposit(
        appointmentId: appointmentId,
        customerEmail: customerEmail,
      );
      if (payment == null || payment.checkoutUrl.isEmpty) {
        return const DepositPollResult(DepositOutcome.failed);
      }
      await launchExternalUrl(payment.checkoutUrl);
    }

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (pollToken.isCancelled) {
        return const DepositPollResult(DepositOutcome.cancelled);
      }
      await Future.delayed(interval);
      if (pollToken.isCancelled) {
        return const DepositPollResult(DepositOutcome.cancelled);
      }
      final status = await ApiService.getBookingStatus(appointmentId);
      if (status != null && (!status.needsDepositPayment || status.depositPaid || status.status == 'BOOKED')) {
        return DepositPollResult(DepositOutcome.paid, status);
      }
    }

    final finalStatus = await ApiService.getBookingStatus(appointmentId);
    return DepositPollResult(DepositOutcome.pending, finalStatus);
  }
}
