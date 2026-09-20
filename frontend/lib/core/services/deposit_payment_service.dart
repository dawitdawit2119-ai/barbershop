import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import '../models/models.dart';
import 'api_service.dart';

class DepositPaymentService {
  static Future<void> launchExternalUrl(String url) async {
    if (url.isEmpty) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  static Future<BookingConfirmation?> payDepositAndPoll({
    required String appointmentId,
    required String customerEmail,
    int maxAttempts = 30,
    Duration interval = const Duration(seconds: 2),
  }) async {
    final payment = await ApiService.initiateDeposit(
      appointmentId: appointmentId,
      customerEmail: customerEmail,
    );
    if (payment == null || payment.checkoutUrl.isEmpty) {
      return null;
    }

    await launchExternalUrl(payment.checkoutUrl);

    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      await Future.delayed(interval);
      final status = await ApiService.getBookingStatus(appointmentId);
      if (status != null && (!status.needsDepositPayment || status.depositPaid || status.status == 'BOOKED')) {
        return status;
      }
    }

    return ApiService.getBookingStatus(appointmentId);
  }
}
