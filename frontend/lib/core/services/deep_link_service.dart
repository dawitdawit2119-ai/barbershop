import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import '../models/booking_prefill.dart';
import '../../apps/auth/email_verify_screen.dart';
import '../../apps/auth/reset_password_screen.dart';
import '../../apps/customer/booking_flow_screen.dart';

/// Handles kemekem:// and https deep links for reset password, email verify, and booking.
///
/// Initialised once at app level with the root [GlobalKey<NavigatorState>] so links work
/// *before* login (password reset / email verification arrive by email while logged out).
/// Booking links need a signed-in customer; they are parked in [pendingBooking] and
/// consumed by the customer shell after authentication.
class DeepLinkService {
  static final _appLinks = AppLinks();
  static StreamSubscription<Uri>? _sub;
  static GlobalKey<NavigatorState>? _navigatorKey;

  /// A booking link that arrived while logged out (or before the customer shell mounted).
  static BookingPrefill? pendingBooking;

  static Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    _navigatorKey = navigatorKey;
    try {
      final initial = await _appLinks.getInitialLink();
      await _handleUri(initial);
    } catch (_) {
      // Platform without deep link support (tests/desktop): ignore.
    }
    _sub?.cancel();
    _sub = _appLinks.uriLinkStream.listen((uri) => _handleUri(uri), onError: (_) {});
  }

  static void dispose() => _sub?.cancel();

  /// Consumes a parked booking link. Returns null when there is none.
  static BookingPrefill? takePendingBooking() {
    final p = pendingBooking;
    pendingBooking = null;
    return p;
  }

  static NavigatorState? get _nav => _navigatorKey?.currentState;

  static Future<void> _handleUri(Uri? uri) async {
    if (uri == null) return;

    if (uri.pathSegments.contains('reset-password') ||
        (uri.queryParameters.containsKey('token') && !uri.pathSegments.contains('verify-email'))) {
      final token = uri.queryParameters['token'];
      if (token != null && token.isNotEmpty) {
        _nav?.push(MaterialPageRoute(builder: (_) => ResetPasswordScreen(initialToken: token)));
      }
      return;
    }

    if (uri.pathSegments.contains('verify-email')) {
      final token = uri.queryParameters['token'];
      _nav?.push(MaterialPageRoute(builder: (_) => EmailVerifyScreen(initialToken: token)));
      return;
    }

    final branchId = uri.queryParameters['branchId'] ?? uri.queryParameters['branch'];
    if (branchId != null && branchId.isNotEmpty) {
      final prefill = BookingPrefill(branchId: branchId);
      final nav = _nav;
      // Only push directly when a navigator is mounted under an authenticated shell;
      // otherwise park it for the customer shell to pick up after login.
      if (nav != null && _customerShellReady) {
        nav.push(MaterialPageRoute(builder: (_) => BookingFlowScreen(prefill: prefill)));
      } else {
        pendingBooking = prefill;
      }
    }
  }

  static bool _customerShellReady = false;

  /// The customer shell calls this on mount / unmount so booking links route correctly.
  static void setCustomerShellReady(bool ready) => _customerShellReady = ready;
}
