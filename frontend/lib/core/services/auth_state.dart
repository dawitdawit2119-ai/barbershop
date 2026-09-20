import 'package:flutter/foundation.dart';
import '../models/auth_session.dart';
import '../utils/user_messages.dart';
import 'api_service.dart';
import 'customer_profile_state.dart';
import 'offline_cache_service.dart';
import 'push_notification_service.dart';
import 'token_storage.dart';

class AuthState extends ChangeNotifier {
  AuthSession? _session;
  bool _loading = false;
  bool _initializing = true;
  String? _error;
  String? _notice;
  bool _offlineRestored = false;
  CustomerProfileState? _profileState;

  AuthSession? get session => _session;
  bool get isAuthenticated => _session != null;
  bool get loading => _loading;
  bool get initializing => _initializing;
  String? get error => _error;

  /// One-shot message for the login screen (e.g. "Your session has expired"). Cleared on read.
  String? takeNotice() {
    final n = _notice;
    _notice = null;
    return n;
  }

  /// True when the app started without connectivity and is running on the cached session.
  /// The session will be re-validated on the next successful request.
  bool get offlineRestored => _offlineRestored;

  AuthState() {
    ApiService.onUnauthorized = _onSessionExpired;
  }

  void attachProfileState(CustomerProfileState profileState) {
    _profileState = profileState;
  }

  Future<void> _syncProfile() async {
    if (_session?.isCustomer == true) {
      await _profileState?.loadForSession(_session);
    } else {
      _profileState?.clear();
    }
  }

  void _bindSession(AuthSession session) {
    _session = session;
    ApiService.setToken(session.token);
    ApiService.setRefreshToken(session.refreshToken);
    OfflineCacheService.currentUserId = session.userId;
  }

  Future<void> restoreSession() async {
    _initializing = true;
    notifyListeners();

    final stored = await TokenStorage.readSession();
    if (stored != null) {
      _bindSession(stored);

      var me = await ApiService.getMeResult();
      if (me.isServerRejection && stored.refreshToken != null) {
        final authResponse = await ApiService.refresh(stored.refreshToken!);
        if (authResponse != null) {
          _bindSession(authResponse);
          await TokenStorage.saveSession(authResponse);
          me = await ApiService.getMeResult();
        }
      }

      if (me.isSuccess && me.data != null) {
        final refreshed = me.data!;
        _offlineRestored = false;
        _bindSession(stored.copyWith(
          token: refreshed.token.isNotEmpty ? refreshed.token : stored.token,
          refreshToken: refreshed.refreshToken ?? stored.refreshToken,
          userId: refreshed.userId,
          email: refreshed.email,
          role: refreshed.role,
          organizationId: refreshed.organizationId,
          branchId: refreshed.branchId,
          customerId: refreshed.customerId,
          barberId: refreshed.barberId,
          permissions: refreshed.permissions,
        ));
        await TokenStorage.saveSession(_session!);
        await _syncProfile();
        await PushNotificationService.registerCurrentDevice();
      } else if (me.isNetworkError) {
        // No connectivity: keep the cached session so barbers can work offline and replay
        // queued actions later. Nothing is cleared until the server explicitly rejects the token.
        _offlineRestored = true;
        await _syncProfile();
      } else {
        // The server rejected the token even after a refresh attempt: sign out for real.
        await _clearLocalSession();
        _notice = UserMessages.sessionExpired;
      }
    }

    _initializing = false;
    notifyListeners();
  }

  Future<bool> login(String email, String password) async {
    _loading = true;
    _error = null;
    notifyListeners();

    final result = await ApiService.loginResult(email, password);

    if (!result.isSuccess || result.data == null) {
      _loading = false;
      _error = result.error ?? 'Incorrect email or password.';
      notifyListeners();
      return false;
    }

    await applySession(result.data!);
    _loading = false;
    notifyListeners();
    return true;
  }

  Future<bool> registerShop({
    required String organizationName,
    required String branchName,
    required String area,
    required String ownerEmail,
    required String ownerPassword,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();

    final session = await ApiService.registerShop(
      organizationName: organizationName,
      branchName: branchName,
      area: area,
      ownerEmail: ownerEmail,
      ownerPassword: ownerPassword,
    );

    if (session == null) {
      _loading = false;
      _error = "We couldn't create your shop. Check the details and try again.";
      notifyListeners();
      return false;
    }

    await applySession(session);
    _loading = false;
    notifyListeners();
    return true;
  }

  Future<bool> registerCustomer({
    required String fullName,
    required String phone,
    required String email,
    required String password,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();

    final session = await ApiService.registerCustomer(
      fullName: fullName,
      phone: phone,
      email: email,
      password: password,
    );

    if (session == null) {
      _loading = false;
      _error = "We couldn't create your account. That email or phone may already be registered.";
      notifyListeners();
      return false;
    }

    await applySession(session);
    _loading = false;
    notifyListeners();
    return true;
  }

  Future<void> applySession(AuthSession session) async {
    _offlineRestored = false;
    _bindSession(session);
    await TokenStorage.saveSession(session);
    await _syncProfile();
    await PushNotificationService.registerCurrentDevice();
    notifyListeners();
  }

  /// Called by the API layer when a token is rejected after refresh. Shows "session expired"
  /// on the login screen instead of leaving the user on a screen where every action fails.
  void _onSessionExpired() {
    if (_session == null) return;
    _notice = UserMessages.sessionExpired;
    _clearLocalSession().then((_) => notifyListeners());
  }

  Future<void> _clearLocalSession() async {
    _session = null;
    _offlineRestored = false;
    ApiService.setToken(null);
    ApiService.setRefreshToken(null);
    OfflineCacheService.currentUserId = null;
    await TokenStorage.clear();
    _profileState?.clear();
  }

  Future<void> logout() async {
    await PushNotificationService.unregisterCurrentDevice();
    await ApiService.logout();
    await _clearLocalSession();
    _error = null;
    notifyListeners();
  }
}
