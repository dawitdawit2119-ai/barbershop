import '../models/auth_session.dart';
import 'api_service.dart';
import 'customer_profile_state.dart';

/// Resolves barber entity ID for the logged-in barber user.
/// Never calls admin APIs — BARBER cannot access `/admin/**`.
Future<String?> resolveBarberId(AuthSession session, String branchId) async {
  if (session.barberId != null && session.barberId!.isNotEmpty) {
    return session.barberId;
  }
  if (session.role != 'BARBER') return null;

  // Refresh from /auth/me in case login response omitted barberId.
  final me = await ApiService.getMe();
  if (me?.barberId != null && me!.barberId!.isNotEmpty) {
    return me.barberId;
  }
  return null;
}

String customerDisplayName(AuthSession? session, [CustomerProfileState? profileState]) {
  if (profileState != null) {
    return profileState.displayName(session);
  }
  if (session == null) return 'Guest';
  return session.email.split('@').first;
}

String customerId(AuthSession? session, [CustomerProfileState? profileState]) {
  if (profileState != null) {
    final id = profileState.customerId(session);
    if (id.isNotEmpty) return id;
  }
  return session?.customerId ?? '';
}

String customerPhone(AuthSession? session, [CustomerProfileState? profileState]) {
  if (profileState != null) {
    return profileState.phone(session);
  }
  return '';
}
