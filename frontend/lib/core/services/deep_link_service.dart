import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import '../models/booking_prefill.dart';
import '../../apps/auth/email_verify_screen.dart';
import '../../apps/auth/reset_password_screen.dart';
import '../../apps/customer/booking_flow_screen.dart';

/// Handles kemekem:// and https deep links for reset password, email verify, and booking.
class DeepLinkService {
  static final _appLinks = AppLinks();
  static StreamSubscription<Uri>? _sub;

  static Future<void> init(BuildContext context) async {
    final initial = await _appLinks.getInitialLink();
    if (context.mounted) await _handleUri(initial, context);
    _sub?.cancel();
    _sub = _appLinks.uriLinkStream.listen((uri) {
      if (context.mounted) _handleUri(uri, context);
    });
  }

  static void dispose() => _sub?.cancel();

  static Future<void> _handleUri(Uri? uri, BuildContext context) async {
    if (uri == null || !context.mounted) return;

    if (uri.pathSegments.contains('reset-password') || uri.queryParameters.containsKey('token')) {
      final token = uri.queryParameters['token'];
      if (token != null && context.mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResetPasswordScreen(initialToken: token)));
      }
      return;
    }

    if (uri.pathSegments.contains('verify-email')) {
      final token = uri.queryParameters['token'];
      if (context.mounted) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => EmailVerifyScreen(initialToken: token)));
      }
      return;
    }

    final branchId = uri.queryParameters['branchId'] ?? uri.queryParameters['branch'];
    if (branchId != null && context.mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => BookingFlowScreen(prefill: BookingPrefill(branchId: branchId))),
      );
    }
  }
}
