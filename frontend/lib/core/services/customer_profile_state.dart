import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../theme/kemekem_theme.dart';
import 'api_result.dart';
import 'api_service.dart';
import '../models/auth_session.dart';

class CustomerProfileState extends ChangeNotifier {
  CustomerProfile? _profile;
  bool _loading = false;
  String? _loadError;

  CustomerProfile? get profile => _profile;
  bool get loading => _loading;
  String? get loadError => _loadError;
  bool get hasProfile => _profile != null;

  Future<void> loadForSession(AuthSession? session) async {
    final customerId = session?.customerId;
    if (customerId == null || customerId.isEmpty) {
      _profile = null;
      _loadError = session?.isCustomer == true
          ? 'Customer profile not linked to this account'
          : null;
      notifyListeners();
      return;
    }

    _loading = true;
    _loadError = null;
    notifyListeners();

    final result = await ApiService.getCustomerProfile(customerId);
    if (result.isSuccess) {
      _profile = result.data;
      _loadError = null;
    } else {
      _profile = null;
      _loadError = result.error ?? 'Could not load customer profile';
    }

    _loading = false;
    notifyListeners();
  }

  Future<ApiResult<CustomerProfile>> updateProfile({
    required String customerId,
    String? fullName,
    String? phone,
    String? preferredPayment,
  }) async {
    final result = await ApiService.updateCustomerProfile(
      customerId: customerId,
      fullName: fullName,
      phone: phone,
      preferredPayment: preferredPayment,
    );
    if (result.isSuccess && result.data != null) {
      _profile = result.data;
      _loadError = null;
      notifyListeners();
    }
    return result;
  }

  void clear() {
    _profile = null;
    _loadError = null;
    notifyListeners();
  }

  String displayName(AuthSession? session) {
    if (_profile != null && _profile!.fullName.isNotEmpty) {
      return _profile!.fullName.split(' ').first;
    }
    if (session?.email != null) {
      return displayNameFromEmail(session!.email);
    }
    return 'Guest';
  }

  String phone(AuthSession? session) {
    if (_profile != null && _profile!.phone.isNotEmpty) {
      return _profile!.phone;
    }
    return '';
  }

  String customerId(AuthSession? session) {
    return session?.customerId ?? _profile?.id ?? '';
  }
}
