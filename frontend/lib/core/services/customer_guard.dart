import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'auth_state.dart';
import 'customer_profile_state.dart';
import 'session_helpers.dart';

/// Returns false when the signed-in account is not linked to a customer record.
bool requireCustomerLinked(BuildContext context, {String? action}) {
  final session = context.read<AuthState>().session;

  if (session == null || !session.isCustomer) {
    _show(context, 'Sign in as a customer to ${action ?? 'continue'}.');
    return false;
  }

  final profileState = context.read<CustomerProfileState>();
  final customerId = session.customerId ?? profileState.profile?.id;

  if (customerId == null || customerId.isEmpty) {
    _show(
      context,
      'Your account is not linked to a customer profile. Contact the shop or re-register.',
    );
    return false;
  }


  return true;
}

/// Returns false when the customer profile does not have a usable phone number.
bool requireCustomerPhone(BuildContext context, {String? action}) {
  if (!requireCustomerLinked(context, action: action)) return false;

  final session = context.read<AuthState>().session;
  final profileState = context.read<CustomerProfileState>();
  final phone = customerPhone(session, profileState);

  if (phone.isNotEmpty) return true;

  _show(
    context,
    profileState.loadError ??
        'Your profile needs a phone number${action != null ? ' to $action' : ''}. Pull to refresh or contact the shop.',
  );
  return false;
}

void _show(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
