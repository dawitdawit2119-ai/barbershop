import 'package:flutter/foundation.dart';
import '../models/auth_session.dart';
import 'api_service.dart';
import 'customer_profile_state.dart';
import 'push_notification_service.dart';
import 'token_storage.dart';

class AuthState extends ChangeNotifier {
  AuthSession? _session;
  bool _loading = false;
  bool _initializing = true;
  String? _error;
  CustomerProfileState? _profileState;

  AuthSession? get session => _session;
  bool get isAuthenticated => _session != null;
  bool get loading => _loading;
  bool get initializing => _initializing;
  String? get error => _error;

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

  Future<void> restoreSession() async {
    _initializing = true;
    notifyListeners();

    final stored = await TokenStorage.readSession();
    if (stored != null) {
      ApiService.setToken(stored.token);
      ApiService.setRefreshToken(stored.refreshToken);

      var refreshed = await ApiService.getMe();
      if (refreshed == null && stored.refreshToken != null) {
        final authResponse = await ApiService.refresh(stored.refreshToken!);
        if (authResponse != null) {
          _session = authResponse;
          ApiService.setToken(authResponse.token);
          ApiService.setRefreshToken(authResponse.refreshToken);
          await TokenStorage.saveSession(authResponse);
          refreshed = authResponse;
        }
      }

      if (refreshed != null) {
        _session = stored.copyWith(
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
        );
        await TokenStorage.saveSession(_session!);
        await _syncProfile();
        await PushNotificationService.registerCurrentDevice();
      } else {
        await TokenStorage.clear();
        ApiService.setToken(null);
        ApiService.setRefreshToken(null);
        _profileState?.clear();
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
      _error = result.error ?? 'Invalid email or password';
      notifyListeners();
      return false;
    }

    final session = result.data!;

    _session = session;
    ApiService.setToken(session.token);
    ApiService.setRefreshToken(session.refreshToken);
    await TokenStorage.saveSession(session);
    await _syncProfile();
    await PushNotificationService.registerCurrentDevice();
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
      _error = 'Registration failed';
      notifyListeners();
      return false;
    }

    _session = session;
    ApiService.setToken(session.token);
    ApiService.setRefreshToken(session.refreshToken);
    await TokenStorage.saveSession(session);
    await _syncProfile();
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
      _error = 'Registration failed';
      notifyListeners();
      return false;
    }

    _session = session;
    ApiService.setToken(session.token);
    ApiService.setRefreshToken(session.refreshToken);
    await TokenStorage.saveSession(session);
    await _syncProfile();
    await PushNotificationService.registerCurrentDevice();
    _loading = false;
    notifyListeners();
    return true;
  }

  Future<void> applySession(AuthSession session) async {
    _session = session;
    ApiService.setToken(session.token);
    ApiService.setRefreshToken(session.refreshToken);
    await TokenStorage.saveSession(session);
    await _syncProfile();
    await PushNotificationService.registerCurrentDevice();
    notifyListeners();
  }

  Future<void> logout() async {
    await PushNotificationService.unregisterCurrentDevice();
    await ApiService.logout();
    _session = null;
    _error = null;
    ApiService.setToken(null);
    ApiService.setRefreshToken(null);
    await TokenStorage.clear();
    _profileState?.clear();
    notifyListeners();
  }
}
