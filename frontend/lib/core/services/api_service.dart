import 'dart:convert';
import 'dart:developer' as developer;
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/auth_session.dart';
import '../models/models.dart';
import 'api_result.dart';
import 'token_storage.dart';

/// HTTP transport + legacy endpoint helpers.
/// Prefer domain clients under `api/` (`AdminApi`, `CustomerApi`, …) for new call sites.
class ApiService {
  static String get baseUrl => ApiConfig.baseUrl;
  static String? _token;
  static String? _refreshToken;

  /// Hard ceiling for any single request so screens never spin forever on a black-holed link.
  static const Duration requestTimeout = Duration(seconds: 15);

  /// Invoked once when an authenticated request is still 401 after a refresh attempt.
  /// `AuthState` wires this to sign the user out and show "session expired".
  static void Function()? onUnauthorized;

  static void setToken(String? token) => _token = token;
  static void setRefreshToken(String? token) => _refreshToken = token;

  /// ISO-8601 with the device's UTC offset (e.g. `2026-09-20T00:00:00+03:00`) so the backend's
  /// `ZonedDateTime` keeps the intended calendar day instead of shifting to the previous UTC day.
  static String localIsoWithOffset(DateTime local) {
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final hh = offset.inHours.abs().toString().padLeft(2, '0');
    final mm = (offset.inMinutes.abs() % 60).toString().padLeft(2, '0');
    final base = local.toIso8601String().split('.').first; // strip millis
    return '$base$sign$hh:$mm';
  }

  static String _dayParam(DateTime date) =>
      Uri.encodeComponent(localIsoWithOffset(DateTime(date.year, date.month, date.day)));

  static Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  /// Public wrapper for modular API clients in `core/services/api/`.
  static Future<http.Response?> send(
    Future<http.Response> Function(Map<String, String> headers) request, {
    bool auth = true,
    bool retryOn401 = true,
  }) =>
      _request(request, auth: auth, retryOn401: retryOn401);

  static Future<http.Response?> _request(
    Future<http.Response> Function(Map<String, String> headers) send, {
    bool auth = true,
    bool retryOn401 = true,
  }) async {
    try {
      var headers = auth ? _headers : const {'Content-Type': 'application/json'};
      var response = await send(headers).timeout(requestTimeout);

      if (response.statusCode == 401 && auth && retryOn401 && _refreshToken != null) {
        final refreshed = await _tryRefreshToken();
        if (refreshed) {
          headers = _headers;
          response = await send(headers).timeout(requestTimeout);
        }
      }
      if (response.statusCode == 401 && auth && _token != null) {
        // Token is dead and could not be refreshed: let AuthState sign the user out once.
        final handler = onUnauthorized;
        if (handler != null) {
          _token = null;
          _refreshToken = null;
          handler();
        }
      }
      return response;
    } catch (e) {
      // Transport failure (offline, DNS, timeout). Callers see `null` and may queue for replay.
      developer.log('API request error: $e');
      return null;
    }
  }

  static Future<bool> _tryRefreshToken() async {
    if (_refreshToken == null) return false;
    try {
      final res = await http.post(
        Uri.parse('$baseUrl/auth/refresh'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'refreshToken': _refreshToken}),
      ).timeout(requestTimeout);
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        final session = AuthSession.fromJson(body);
        _token = session.token;
        _refreshToken = session.refreshToken ?? _refreshToken;
        await TokenStorage.saveSession(session);
        return true;
      }
    } catch (e) {
      developer.log('Token refresh error: $e');
    }
    return false;
  }

  static Future<AuthSession?> login(String email, String password) async {
    final result = await loginResult(email, password);
    return result.data;
  }

  static Future<ApiResult<AuthSession>> loginResult(String email, String password) async {
    final url = '$baseUrl/auth/login';
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email.trim(), 'password': password}),
      ).timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final data = AuthSession.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
        return ApiResult.success(data);
      }

      String? serverMessage;
      try {
        final body = jsonDecode(response.body);
        if (body is Map && body['message'] is String) {
          serverMessage = body['message'] as String;
        }
      } catch (_) {}

      if (response.statusCode == 401) {
        return ApiResult.failure(serverMessage ?? 'Incorrect email or password.', statusCode: 401);
      }
      if (response.statusCode == 403) {
        return ApiResult.failure(serverMessage ?? 'This account is disabled. Contact your shop admin.',
            statusCode: 403);
      }
      if (response.statusCode == 429) {
        return const ApiResult.failure('Too many attempts. Please wait a minute and try again.',
            statusCode: 429);
      }
      developer.log('Login failed: HTTP ${response.statusCode} at $url');
      return ApiResult.failure(
        serverMessage ?? "We couldn't sign you in right now. Please try again in a moment.",
        statusCode: response.statusCode,
      );
    } catch (e) {
      // Keep the technical detail in the log; the user only needs to know they're offline.
      developer.log('Login transport error at $url: $e');
      return const ApiResult.failure(
        "Can't connect to the server. Check your internet connection and try again.",
      );
    }
  }

  /// Re-sends the email verification link for the signed-in user.
  static Future<ApiResult<void>> resendVerificationEmail() async {
    final res = await _request(
      (headers) => http.post(Uri.parse('$baseUrl/auth/resend-verification'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<AuthSession?> refresh(String refreshToken) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/auth/refresh'),
        headers: headers,
        body: jsonEncode({'refreshToken': refreshToken}),
      ),
      auth: false,
      retryOn401: false,
    );
    if (res != null && res.statusCode == 200) {
      return AuthSession.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<void> logout() async {
    await _request(
      (headers) => http.post(Uri.parse('$baseUrl/auth/logout'), headers: headers),
      retryOn401: false,
    );
  }

  static Future<AuthSession?> registerShop({
    required String organizationName,
    required String branchName,
    required String area,
    required String ownerEmail,
    required String ownerPassword,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/auth/register/shop'),
        headers: headers,
        body: jsonEncode({
          'organizationName': organizationName,
          'branchName': branchName,
          'area': area,
          'ownerEmail': ownerEmail,
          'ownerPassword': ownerPassword,
        }),
      ),
      auth: false,
      retryOn401: false,
    );
    if (res != null && res.statusCode == 200) {
      return AuthSession.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<AuthSession?> registerCustomer({
    required String fullName,
    required String phone,
    required String email,
    required String password,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/auth/register/customer'),
        headers: headers,
        body: jsonEncode({
          'fullName': fullName,
          'phone': phone,
          'email': email,
          'password': password,
        }),
      ),
      auth: false,
      retryOn401: false,
    );
    if (res != null && res.statusCode == 200) {
      return AuthSession.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<AuthSession?> getMe() async => (await getMeResult()).data;

  /// Like [getMe] but distinguishes "offline" (network error) from "token rejected" (401/403)
  /// so session restore can keep a cached session while the phone has no signal.
  static Future<ApiResult<AuthSession>> getMeResult() async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/auth/me'), headers: headers),
      retryOn401: true,
    );
    if (res != null && res.statusCode == 200) {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      return ApiResult.success(AuthSession(
        token: _token ?? '',
        refreshToken: _refreshToken,
        userId: body['userId']?.toString() ?? '',
        email: body['email'] ?? '',
        role: body['role'] ?? '',
        organizationId: body['organizationId']?.toString(),
        branchId: body['branchId']?.toString(),
        customerId: body['customerId']?.toString(),
        barberId: body['barberId']?.toString(),
        permissions: (body['permissions'] as List<dynamic>?)?.map((p) => p.toString()).toList() ?? const [],
      ));
    }
    if (res == null) return const ApiResult.failure('offline');
    return ApiResult.failure(errorFromResponse(res), statusCode: res.statusCode);
  }

  static Future<List<DiscoveryBranch>> getDiscoveryBranches({
    double? lat,
    double? lng,
    double? maxDistanceKm,
    String? search,
  }) async {
    final params = <String, String>{};
    if (lat != null) params['lat'] = lat.toString();
    if (lng != null) params['lng'] = lng.toString();
    if (maxDistanceKm != null) params['maxDistanceKm'] = maxDistanceKm.toString();
    if (search != null && search.isNotEmpty) params['search'] = search;
    final uri = Uri.parse('$baseUrl/discovery/branches').replace(queryParameters: params.isEmpty ? null : params);
    final res = await _request((headers) => http.get(uri, headers: headers), auth: false);
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((b) => DiscoveryBranch.fromJson(b as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<DiscoveryBranch?> getBranchQr(String branchId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/discovery/branches/$branchId/qr'), headers: headers),
      auth: false,
    );
    if (res != null && res.statusCode == 200) {
      return DiscoveryBranch.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<PriceQuote?> getPricingQuote({
    required String serviceId,
    String? barberId,
    required DateTime bookingTime,
  }) async {
    final params = {
      'serviceId': serviceId,
      'bookingTime': bookingTime.toUtc().toIso8601String(),
      if (barberId != null) 'barberId': barberId,
    };
    final uri = Uri.parse('$baseUrl/features/pricing/quote').replace(queryParameters: params);
    final res = await _request((headers) => http.get(uri, headers: headers));
    if (res != null && res.statusCode == 200) {
      return PriceQuote.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<WaitlistEntry?> joinSlotWaitlist({
    required String branchId,
    required String customerName,
    required String customerPhone,
    String? customerId,
    String? serviceId,
    String? preferredBarberId,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/features/waitlist/join'),
        headers: headers,
        body: jsonEncode({
          'branchId': branchId,
          'customerName': customerName,
          'customerPhone': customerPhone,
          if (customerId != null) 'customerId': customerId,
          if (serviceId != null) 'serviceId': serviceId,
          if (preferredBarberId != null) 'preferredBarberId': preferredBarberId,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return WaitlistEntry.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<LoyaltyRedemption>> redeemLoyalty({
    required String barberId,
    required int pointsToRedeem,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/loyalty/redeem'),
        headers: headers,
        body: jsonEncode({'barberId': barberId, 'pointsToRedeem': pointsToRedeem}),
      ),
    );
    return parseJsonResult(res, LoyaltyRedemption.fromJson);
  }

  static Future<CustomerMembershipSummary?> renewMembership() async {
    final res = await _request(
      (headers) => http.post(Uri.parse('$baseUrl/memberships/renew'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return CustomerMembershipSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<String?> uploadHaircutPhoto({
    required String customerId,
    required List<int> fileBytes,
    required String fileName,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/media/upload/haircut?customerId=$customerId');
      final request = http.MultipartRequest('POST', uri);
      if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
      request.files.add(http.MultipartFile.fromBytes('file', fileBytes, filename: fileName));
      final streamed = await request.send();
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode == 401 && _refreshToken != null) {
        if (await _tryRefreshToken()) {
          return uploadHaircutPhoto(customerId: customerId, fileBytes: fileBytes, fileName: fileName);
        }
      }
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        return body['photoUrl'] as String?;
      }
    } catch (e) {
      developer.log('Error uploading haircut photo: $e');
    }
    return null;
  }

  static Future<List<StyleRecommendation>> getStyleRecommendations({
    String faceShape = 'OVAL',
    String? customerId,
  }) async {
    final params = <String, String>{'faceShape': faceShape};
    if (customerId != null && customerId.isNotEmpty) {
      params['customerId'] = customerId;
    }
    final uri = Uri.parse('$baseUrl/recommendations/styles').replace(queryParameters: params);
    final res = await _request((headers) => http.get(uri, headers: headers), auth: customerId != null);
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => StyleRecommendation.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<CustomerPassport?> getCustomerPassport(String customerId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/recommendations/passport/$customerId'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return CustomerPassport.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<CustomerPassport?> updateCustomerPassport({
    required String customerId,
    String? faceShape,
    String? hairType,
    String? preferredStyle,
    String? maintenanceLevel,
  }) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/recommendations/passport/$customerId'),
        headers: headers,
        body: jsonEncode({
          if (faceShape != null) 'faceShape': faceShape,
          if (hairType != null) 'hairType': hairType,
          if (preferredStyle != null) 'preferredStyle': preferredStyle,
          if (maintenanceLevel != null) 'maintenanceLevel': maintenanceLevel,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return CustomerPassport.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<NotificationLog>> getNotificationLogs() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/notifications/logs'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((n) => NotificationLog.fromJson(n as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<NotificationLog>> getMyNotifications() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/notifications/mine'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((n) => NotificationLog.fromJson(n as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<void>> leaveQueue(String queueId) async {
    final res = await _request(
      (headers) => http.post(Uri.parse('$baseUrl/queue/$queueId/leave'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<List<Supplier>> getSuppliers() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/inventory/procurement/suppliers'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => Supplier.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<PurchaseOrder>> getPurchaseOrders() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/inventory/procurement/orders'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((o) => PurchaseOrder.fromJson(o as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<PurchaseOrder?> createPurchaseOrder({
    required String branchId,
    required String supplierId,
    required String inventoryItemId,
    required int quantity,
    required double unitCostEtb,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/inventory/procurement/orders'),
        headers: headers,
        body: jsonEncode({
          'branchId': branchId,
          'supplierId': supplierId,
          'inventoryItemId': inventoryItemId,
          'quantity': quantity,
          'unitCostEtb': unitCostEtb,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return PurchaseOrder.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<PurchaseOrder?> receivePurchaseOrder(String purchaseOrderId) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/inventory/procurement/orders/$purchaseOrderId/receive'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return PurchaseOrder.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<ReviewSummary>> getBarberReviews(String barberId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/reviews/barber/$barberId'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((r) => ReviewSummary.fromJson(r as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<ReviewSummary>> getPendingBranchReviews(String branchId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/reviews/branch/$branchId/pending'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((r) => ReviewSummary.fromJson(r as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ReviewSummary?> moderateReview(String reviewId, String status) async {
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/reviews/$reviewId/moderate'),
        headers: headers,
        body: jsonEncode({'status': status}),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return ReviewSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ReviewSummary?> respondToReview(String reviewId, String ownerResponse) async {
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/reviews/$reviewId/respond'),
        headers: headers,
        body: jsonEncode({'ownerResponse': ownerResponse}),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return ReviewSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<SaasPlan>> getSaasPlans() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/saas/plans'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((p) => SaasPlan.fromJson(p as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<BranchOption>> getBookingBranches() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/booking/branches'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((b) => BranchOption.fromJson(b as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<BranchCatalog?> getBookingCatalog(String branchId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/booking/catalog/$branchId'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return BranchCatalog.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<DateTime>> getAvailableSlots(String barberId, String serviceId, DateTime date) async {
    final dateParam = _dayParam(date);
    final res = await _request(
      (headers) => http.get(
        Uri.parse('$baseUrl/booking/slots?barberId=$barberId&serviceId=$serviceId&date=$dateParam'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => DateTime.parse(s as String).toLocal()).toList();
    }
    return [];
  }

  static Future<FastestSlotOption?> getFastestSlot(String branchId, String serviceId, DateTime date) async {
    final dateParam = _dayParam(date);
    final res = await _request(
      (headers) => http.get(
        Uri.parse('$baseUrl/booking/fastest?branchId=$branchId&serviceId=$serviceId&date=$dateParam'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return FastestSlotOption.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<BookingConfirmation>> createBooking({
    required String branchId,
    required String barberId,
    required String serviceId,
    required DateTime startTime,
    String? customerId,
    String? notes,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/booking'),
        headers: headers,
        body: jsonEncode({
          'branchId': branchId,
          'barberId': barberId,
          'serviceId': serviceId,
          'startTime': startTime.toUtc().toIso8601String(),
          if (customerId != null) 'customerId': customerId,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        }),
      ),
    );
    return parseJsonResult(res, BookingConfirmation.fromJson);
  }

  static Future<BookingConfirmation?> getBookingStatus(String appointmentId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/booking/$appointmentId/status'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return BookingConfirmation.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<PaymentInitiation?> initiateDeposit({
    required String appointmentId,
    required String customerEmail,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/payment/deposit'),
        headers: headers,
        body: jsonEncode({
          'appointmentId': appointmentId,
          'customerEmail': customerEmail,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return PaymentInitiation.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<WaitlistOffer>> getWaitlistOffers() async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/features/waitlist/my-offers'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((o) => WaitlistOffer.fromJson(o as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<BookingConfirmation?> acceptWaitlistOffer(String waitlistEntryId) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/features/waitlist/$waitlistEntryId/accept'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return BookingConfirmation.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> declineWaitlistOffer(String waitlistEntryId) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/features/waitlist/$waitlistEntryId/decline'),
        headers: headers,
      ),
    );
    return res != null && (res.statusCode == 200 || res.statusCode == 204);
  }

  static Future<LiveShopStatus?> getLiveShopStatus(String branchId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/liveshop/$branchId'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return LiveShopStatus.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<QueueItem>> getActiveQueue(String branchId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/queue/active/$branchId'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((q) => QueueItem.fromJson(q as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<QueueSnapshot?> fetchQueueSnapshot(String branchId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/queue/snapshot/$branchId'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return QueueSnapshot.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<QueueItem>> joinQueue(String branchId, String customerName, String phone) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/queue/join'),
        headers: headers,
        body: jsonEncode({'branchId': branchId, 'customerName': customerName, 'customerPhone': phone}),
      ),
    );
    return parseJsonResult(res, QueueItem.fromJson);
  }

  static Future<ApiResult<void>> updateQueueStatus(
    String queueId,
    String newStatus, {
    int? expectedVersion,
  }) async {
    final body = <String, dynamic>{'status': newStatus};
    if (expectedVersion != null) {
      body['expectedVersion'] = expectedVersion;
    }
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/queue/$queueId/status'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<AppointmentSummary?> getNextAppointment(String barberId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/appointments/barber/$barberId/next'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return AppointmentSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<AppointmentSummary>> getBarberTodayAppointments(String barberId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/appointments/barber/$barberId/today'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((a) => AppointmentSummary.fromJson(a as Map<String, dynamic>)).toList();
    }
    return [];
  }

  /// Legacy nullable wrapper. Prefer [completeAppointmentResult], which tells callers whether a
  /// `null` meant "offline" (safe to queue) or "server rejected" (must not be queued).
  static Future<CompleteServiceResult?> completeAppointment({
    required String appointmentId,
    required String paymentMethod,
    double discount = 0,
    double tip = 0,
    String? guardSides,
    String? neckline,
    String? beardNotes,
    String? customNotes,
    int loyaltyPointsToRedeem = 0,
    String? photoUrl,
    List<Map<String, dynamic>>? tenders,
  }) async {
    final result = await completeAppointmentResult(
      appointmentId: appointmentId,
      paymentMethod: paymentMethod,
      discount: discount,
      tip: tip,
      guardSides: guardSides,
      neckline: neckline,
      beardNotes: beardNotes,
      customNotes: customNotes,
      loyaltyPointsToRedeem: loyaltyPointsToRedeem,
      photoUrl: photoUrl,
      tenders: tenders,
    );
    return result.data;
  }

  static Future<ApiResult<CompleteServiceResult>> completeAppointmentResult({
    required String appointmentId,
    required String paymentMethod,
    double discount = 0,
    double tip = 0,
    String? guardSides,
    String? neckline,
    String? beardNotes,
    String? customNotes,
    int loyaltyPointsToRedeem = 0,
    String? photoUrl,
    List<Map<String, dynamic>>? tenders,
  }) async {
    final notes = photoUrl != null && photoUrl.isNotEmpty
        ? '${customNotes ?? ''}\nPhoto: $photoUrl'.trim()
        : customNotes;
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/appointments/$appointmentId/complete'),
        headers: headers,
        body: jsonEncode({
          'paymentMethod': paymentMethod,
          'discount': discount,
          'tip': tip,
          if (guardSides != null && guardSides.isNotEmpty) 'guardSides': guardSides,
          if (neckline != null && neckline.isNotEmpty) 'neckline': neckline,
          if (beardNotes != null && beardNotes.isNotEmpty) 'beardNotes': beardNotes,
          if (notes != null && notes.isNotEmpty) 'customNotes': notes,
          if (loyaltyPointsToRedeem > 0) 'loyaltyPointsToRedeem': loyaltyPointsToRedeem,
          if (tenders != null && tenders.isNotEmpty) 'tenders': tenders,
        }),
      ),
    );
    return parseJsonResult(res, CompleteServiceResult.fromJson);
  }

  /// Legacy nullable wrapper. Prefer [updateAppointmentStatusResult].
  static Future<AppointmentSummary?> updateAppointmentStatus(String appointmentId, String status) async =>
      (await updateAppointmentStatusResult(appointmentId, status)).data;

  static Future<ApiResult<AppointmentSummary>> updateAppointmentStatusResult(
      String appointmentId, String status) async {
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/appointments/$appointmentId/status'),
        headers: headers,
        body: jsonEncode({'status': status}),
      ),
    );
    return parseJsonResult(res, AppointmentSummary.fromJson);
  }

  static Future<List<HaircutHistoryItem>> getHaircutHistory(String customerId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/customers/$customerId/history'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((h) => HaircutHistoryItem.fromJson(h as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<ManualPaymentSubmission>> submitManualPayment({
    String? appointmentId,
    required String customerId,
    required String senderName,
    required String senderPhone,
    required String paymentMethod,
    required String transactionReference,
    required double amountEtb,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/payment/manual/submit'),
        headers: headers,
        body: jsonEncode({
          if (appointmentId != null) 'appointmentId': appointmentId,
          'customerId': customerId,
          'senderName': senderName,
          'senderPhone': senderPhone,
          'paymentMethod': paymentMethod,
          'transactionReference': transactionReference,
          'amountEtb': amountEtb,
        }),
      ),
    );
    return parseJsonResult(res, ManualPaymentSubmission.fromJson);
  }

  /// The signed-in customer's own Telebirr / CBE Birr submissions with their verification status.
  static Future<ApiResult<List<ManualPaymentSubmission>>> getMyPayments() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/payment/manual/mine'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return ApiResult.success(
        list.map((p) => ManualPaymentSubmission.fromJson(p as Map<String, dynamic>)).toList(),
      );
    }
    return ApiResult.failure(errorFromResponse(res), statusCode: res?.statusCode);
  }

  static Future<List<ManualPaymentSubmission>> getPendingPayments() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/payment/manual/pending'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((p) => ManualPaymentSubmission.fromJson(p as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ManualPaymentSubmission?> verifyPayment({
    required String submissionId,
    required String verifierUserId,
    required bool approve,
    String? notes,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/payment/manual/verify'),
        headers: headers,
        body: jsonEncode({
          'submissionId': submissionId,
          'verifierUserId': verifierUserId,
          'approve': approve,
          'notes': notes,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return ManualPaymentSubmission.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ManualPaymentSubmission?> getPaymentByTxRef(String txRef) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/payment/manual/txref/$txRef'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return ManualPaymentSubmission.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ManualPaymentSubmission?> verifyPaymentByTxRef({
    required String transactionReference,
    required String verifierUserId,
    required bool approve,
    String? notes,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/payment/manual/verify-by-txref'),
        headers: headers,
        body: jsonEncode({
          'transactionReference': transactionReference,
          'verifierUserId': verifierUserId,
          'approve': approve,
          'notes': notes,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return ManualPaymentSubmission.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<OrganizationOverview?> getOrganizationOverview() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/branches/overview'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return OrganizationOverview.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<InventoryItemSummary>> getBranchInventory(String branchId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/inventory/branch/$branchId'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((i) => InventoryItemSummary.fromJson(i as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<StaffPayoutReport?> getStaffPayout(String barberId, DateTime start, DateTime end) async {
    final startParam = Uri.encodeComponent(start.toUtc().toIso8601String());
    final endParam = Uri.encodeComponent(end.toUtc().toIso8601String());
    final res = await _request(
      (headers) => http.get(
        Uri.parse('$baseUrl/staff/$barberId/payout?start=$startParam&end=$endParam'),
        headers: headers,
      ),
    );
    if (res != null && res.statusCode == 200) {
      return StaffPayoutReport.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<String?> queryBarberAssistant(
    String prompt,
    String customerPhone, {
    String? branchId,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/ai/barber-query'),
        headers: headers,
        body: jsonEncode({
          'prompt': prompt,
          'customerPhone': customerPhone,
          if (branchId != null && branchId.isNotEmpty) 'branchId': branchId,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      return body['answer'] as String?;
    }
    return null;
  }

  static Future<ApiResult<void>> attachHaircutPhotos({
    required String historyId,
    required List<String> photoUrls,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/recommendations/history/$historyId/photos'),
        headers: headers,
        body: jsonEncode({'photoUrls': photoUrls}),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<HaircutHistoryItem>> createHaircutHistory({
    required String customerId,
    required String barberId,
    required String serviceName,
    String? guardSides,
    String? neckline,
    String? beardNotes,
    String? customNotes,
    List<String>? photoUrls,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/customers/history'),
        headers: headers,
        body: jsonEncode({
          'customerId': customerId,
          'barberId': barberId,
          'serviceName': serviceName,
          if (guardSides != null) 'guardSides': guardSides,
          if (neckline != null) 'neckline': neckline,
          if (beardNotes != null) 'beardNotes': beardNotes,
          if (customNotes != null) 'customNotes': customNotes,
          if (photoUrls != null) 'photoUrls': photoUrls,
        }),
      ),
    );
    if (res != null && (res.statusCode == 200 || res.statusCode == 201)) {
      return ApiResult.success(HaircutHistoryItem.fromJson(jsonDecode(res.body) as Map<String, dynamic>));
    }
    return ApiResult.failure(res == null ? 'Network error' : 'Could not save haircut note (${res.statusCode})');
  }

  static Future<List<AdminServiceDto>> listAdminServices(String branchId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/branches/$branchId/services'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => AdminServiceDto.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<AdminServiceDto?> createService({
    required String branchId,
    required String name,
    required String description,
    required int durationMinutes,
    required double priceEtb,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/branches/$branchId/services'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'description': description,
          'durationMinutes': durationMinutes,
          'priceEtb': priceEtb,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return AdminServiceDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<AdminServiceDto?> updateService({
    required String serviceId,
    required String name,
    required String description,
    required int durationMinutes,
    required double priceEtb,
  }) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/admin/services/$serviceId'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'description': description,
          'durationMinutes': durationMinutes,
          'priceEtb': priceEtb,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return AdminServiceDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<bool> deleteService(String serviceId) async {
    final res = await _request((headers) => http.delete(Uri.parse('$baseUrl/admin/services/$serviceId'), headers: headers));
    return res?.statusCode == 204;
  }

  static Future<List<AdminBarberDto>> listAdminBarbers(String branchId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/branches/$branchId/barbers'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((b) => AdminBarberDto.fromJson(b as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<AdminBarberDto?> createBarber({
    required String branchId,
    required String fullName,
    required String phone,
    String compensationType = 'COMMISSION',
    double commissionRate = 40,
    double monthlySalary = 0,
    double chairRentWeekly = 0,
    bool isAvailable = true,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/branches/$branchId/barbers'),
        headers: headers,
        body: jsonEncode({
          'fullName': fullName,
          'phone': phone,
          'compensationType': compensationType,
          'commissionRate': commissionRate,
          'monthlySalary': monthlySalary,
          'chairRentWeekly': chairRentWeekly,
          'isAvailable': isAvailable,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return AdminBarberDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<AdminBarberDto?> updateBarber({
    required String barberId,
    required String fullName,
    required String phone,
    required String compensationType,
    required double commissionRate,
    double monthlySalary = 0,
    double chairRentWeekly = 0,
    required bool isAvailable,
  }) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/admin/barbers/$barberId'),
        headers: headers,
        body: jsonEncode({
          'fullName': fullName,
          'phone': phone,
          'compensationType': compensationType,
          'commissionRate': commissionRate,
          'monthlySalary': monthlySalary,
          'chairRentWeekly': chairRentWeekly,
          'isAvailable': isAvailable,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return AdminBarberDto.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<ScheduleDto>> getBarberSchedules(String barberId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/barbers/$barberId/schedules'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => ScheduleDto.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<ScheduleDto>> replaceBarberSchedules(String barberId, List<Map<String, dynamic>> entries) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/admin/barbers/$barberId/schedules'),
        headers: headers,
        body: jsonEncode(entries),
      ),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => ScheduleDto.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<MembershipPlan>> getMembershipPlans() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/memberships/plans'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((p) => MembershipPlan.fromJson(p as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<CustomerMembershipSummary?> getMyMembership() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/memberships/me'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return CustomerMembershipSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<CustomerMembershipSummary?> subscribeMembership(String membershipId) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/memberships/subscribe'),
        headers: headers,
        body: jsonEncode({'membershipId': membershipId}),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return CustomerMembershipSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<AppointmentSummary>> getReviewableAppointments() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/reviews/reviewable'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((a) => AppointmentSummary.fromJson(a as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ReviewSummary?> submitReview({
    required String appointmentId,
    required int haircutRating,
    required int cleanlinessRating,
    required int waitTimeRating,
    String? comment,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/reviews/submit'),
        headers: headers,
        body: jsonEncode({
          'appointmentId': appointmentId,
          'haircutRating': haircutRating,
          'cleanlinessRating': cleanlinessRating,
          'waitTimeRating': waitTimeRating,
          if (comment != null) 'comment': comment,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return ReviewSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<LoyaltySummary>> getMyLoyalty() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/loyalty/me'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((l) => LoyaltySummary.fromJson(l as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<CustomerProfile>> getCustomerProfile(String customerId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/customers/$customerId'), headers: headers),
    );
    return parseJsonResult(res, CustomerProfile.fromJson);
  }

  static Future<ApiResult<CustomerProfile>> updateCustomerProfile({
    required String customerId,
    String? fullName,
    String? phone,
    String? preferredPayment,
  }) async {
    final body = <String, dynamic>{};
    if (fullName != null) body['fullName'] = fullName;
    if (phone != null) body['phone'] = phone;
    if (preferredPayment != null) body['preferredPayment'] = preferredPayment;
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/customers/$customerId'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    return parseJsonResult(res, CustomerProfile.fromJson);
  }

  static Future<ApiResult<void>> forgotPassword(String email) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/auth/forgot-password'),
        headers: headers,
        body: jsonEncode({'email': email}),
      ),
      auth: false,
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<void>> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/auth/reset-password'),
        headers: headers,
        body: jsonEncode({'token': token, 'newPassword': newPassword}),
      ),
      auth: false,
    );
    return parseVoidResult(res);
  }

  static Future<List<AppointmentSummary>> getUpcomingAppointments() async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/appointments/customer/upcoming'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((a) => AppointmentSummary.fromJson(a as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<BookingConfirmation>> cancelBooking(String appointmentId) async {
    final res = await _request(
      (headers) => http.delete(Uri.parse('$baseUrl/booking/$appointmentId'), headers: headers),
    );
    return parseJsonResult(res, BookingConfirmation.fromJson);
  }

  static Future<List<ErpUserSummary>> listErpUsers() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/erp/users'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((u) => ErpUserSummary.fromJson(u as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<ErpUserSummary>> createErpUser({
    required String email,
    required String password,
    required String displayName,
    required String roleId,
    String? branchId,
    String? barberId,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/erp/users'),
        headers: headers,
        body: jsonEncode({
          'email': email,
          'password': password,
          'displayName': displayName,
          'roleId': roleId,
          if (branchId != null) 'branchId': branchId,
          if (barberId != null) 'barberId': barberId,
        }),
      ),
    );
    return parseJsonResult(res, ErpUserSummary.fromJson);
  }

  static Future<ApiResult<ErpUserSummary>> inviteErpUser({
    required String email,
    required String displayName,
    required String roleId,
    String? branchId,
    String? barberId,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/erp/users/invite'),
        headers: headers,
        body: jsonEncode({
          'email': email,
          'displayName': displayName,
          'roleId': roleId,
          if (branchId != null) 'branchId': branchId,
          if (barberId != null) 'barberId': barberId,
        }),
      ),
    );
    return parseJsonResult(res, ErpUserSummary.fromJson);
  }

  static Future<ApiResult<ErpUserSummary>> resendErpInvite(String userId) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/erp/users/$userId/invite'),
        headers: headers,
      ),
    );
    return parseJsonResult(res, ErpUserSummary.fromJson);
  }

  static Future<ApiResult<ErpUserSummary>> updateErpUser({
    required String userId,
    String? displayName,
    String? roleId,
    String? branchId,
    String? barberId,
    String? password,
    bool? active,
    bool clearBranch = false,
    bool clearBarber = false,
  }) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/admin/erp/users/$userId'),
        headers: headers,
        body: jsonEncode({
          if (displayName != null) 'displayName': displayName,
          if (roleId != null) 'roleId': roleId,
          if (!clearBranch && branchId != null) 'branchId': branchId,
          if (!clearBarber && barberId != null) 'barberId': barberId,
          if (password != null && password.isNotEmpty) 'password': password,
          if (active != null) 'active': active,
          if (clearBranch) 'clearBranch': true,
          if (clearBarber) 'clearBarber': true,
        }),
      ),
    );
    return parseJsonResult(res, ErpUserSummary.fromJson);
  }

  static Future<List<ErpRoleSummary>> listErpRoles() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/erp/roles'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((r) => ErpRoleSummary.fromJson(r as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<ErpRoleSummary>> createErpRole({
    required String name,
    String description = '',
    List<String> permissionCodes = const [],
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/erp/roles'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'description': description,
          'permissionCodes': permissionCodes,
        }),
      ),
    );
    return parseJsonResult(res, ErpRoleSummary.fromJson);
  }

  static Future<List<CrmCustomerProfile>> listCrmCustomers() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/crm/customers'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((c) => CrmCustomerProfile.fromJson(c as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<void>> updateInventoryItem({
    required String itemId,
    int? quantity,
    int? minThreshold,
    double? priceEtb,
  }) async {
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/admin/erp/inventory/$itemId'),
        headers: headers,
        body: jsonEncode({
          if (quantity != null) 'quantity': quantity,
          if (minThreshold != null) 'minThreshold': minThreshold,
          if (priceEtb != null) 'priceEtb': priceEtb,
        }),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<InventoryItemSummary>> createInventoryItem({
    required String branchId,
    required String name,
    String category = 'PRODUCT',
    int quantity = 0,
    String unit = 'pcs',
    int minThreshold = 5,
    double priceEtb = 0,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/erp/branches/$branchId/inventory'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'category': category,
          'quantity': quantity,
          'unit': unit,
          'minThreshold': minThreshold,
          'priceEtb': priceEtb,
        }),
      ),
    );
    return parseJsonResult(res, InventoryItemSummary.fromJson);
  }

  static Future<List<BranchOption>> listErpBranches() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/erp/branches'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((b) => BranchOption.fromJson(b as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<AuditLogEntry>> getAuditLogs() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/audit/logs'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((l) => AuditLogEntry.fromJson(l as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<FinanceSummary?> getFinanceSummary(DateTime start, DateTime end) async {
    final startStr = start.toIso8601String().split('T').first;
    final endStr = end.toIso8601String().split('T').first;
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/finance/summary?start=$startStr&end=$endStr'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return FinanceSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<OrgSettings?> getOrgSettings() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/settings'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return OrgSettings.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<OrgSettings>> updateOrgSettings(Map<String, String> values) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/admin/settings'),
        headers: headers,
        body: jsonEncode({'values': values}),
      ),
    );
    return parseJsonResult(res, OrgSettings.fromJson);
  }

  static Future<ApiResult<BranchOption>> createErpBranch({
    required String name,
    required String area,
    required String locationCity,
    int chairsCount = 4,
    double? latitude,
    double? longitude,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/erp/branches'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'area': area,
          'locationCity': locationCity,
          'chairsCount': chairsCount,
          'active': true,
          if (latitude != null) 'latitude': latitude,
          if (longitude != null) 'longitude': longitude,
        }),
      ),
    );
    return parseJsonResult(res, BranchOption.fromJson);
  }

  static Future<List<BranchHoliday>> listBranchHolidays(String branchId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/admin/booking-availability/branches/$branchId/holidays'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((h) => BranchHoliday.fromJson(h as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<BranchHoliday>> addBranchHoliday({
    required String branchId,
    required String name,
    required DateTime holidayDate,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/booking-availability/branches/$branchId/holidays'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'holidayDate': holidayDate.toIso8601String().split('T').first,
        }),
      ),
    );
    return parseJsonResult(res, BranchHoliday.fromJson);
  }

  static Future<ApiResult<void>> deleteBranchHoliday(String holidayId) async {
    final res = await _request(
      (headers) => http.delete(Uri.parse('$baseUrl/admin/booking-availability/holidays/$holidayId'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<List<BarberScheduleBreak>> listAdminBarberBreaks(String barberId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/admin/booking-availability/barbers/$barberId/breaks'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((b) => BarberScheduleBreak.fromJson(b as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<BarberScheduleBreak>> addAdminBarberBreak({
    required String barberId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    String? label,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/booking-availability/barbers/$barberId/breaks'),
        headers: headers,
        body: jsonEncode({
          'dayOfWeek': dayOfWeek,
          'startTime': startTime,
          'endTime': endTime,
          if (label != null) 'label': label,
        }),
      ),
    );
    return parseJsonResult(res, BarberScheduleBreak.fromJson);
  }

  static Future<ApiResult<void>> deleteAdminBarberBreak(String breakId) async {
    final res = await _request(
      (headers) => http.delete(Uri.parse('$baseUrl/admin/booking-availability/breaks/$breakId'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<List<BarberTimeOff>> listAdminBarberTimeOff(String barberId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/admin/booking-availability/barbers/$barberId/time-off'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((t) => BarberTimeOff.fromJson(t as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<BarberTimeOff>> addAdminBarberTimeOff({
    required String barberId,
    required DateTime startDate,
    required DateTime endDate,
    String? reason,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/admin/booking-availability/barbers/$barberId/time-off'),
        headers: headers,
        body: jsonEncode({
          'startDate': startDate.toIso8601String().split('T').first,
          'endDate': endDate.toIso8601String().split('T').first,
          if (reason != null) 'reason': reason,
        }),
      ),
    );
    return parseJsonResult(res, BarberTimeOff.fromJson);
  }

  static Future<ApiResult<void>> deleteAdminBarberTimeOff(String timeOffId) async {
    final res = await _request(
      (headers) => http.delete(Uri.parse('$baseUrl/admin/booking-availability/time-off/$timeOffId'), headers: headers),
    );
    return parseVoidResult(res);
  }

  /// POS checkout. Pass a stable [operationId] (UUID generated once per checkout attempt) so a
  /// retried request after a slow network or double tap never creates a second order.
  static Future<ApiResult<void>> posCheckout({
    required String branchId,
    required String customerId,
    required String barberId,
    required double subtotal,
    required String paymentMethod,
    double discount = 0,
    List<Map<String, dynamic>>? items,
    List<Map<String, dynamic>>? tenders,
    String? operationId,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/pos/checkout'),
        headers: headers,
        body: jsonEncode({
          if (operationId != null) 'operationId': operationId,
          'branchId': branchId,
          'customerId': customerId,
          'barberId': barberId,
          'subtotal': subtotal,
          'discount': discount,
          'paymentMethod': paymentMethod,
          if (items != null) 'items': items,
          if (tenders != null && tenders.isNotEmpty) 'tenders': tenders,
        }),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<void>> registerDeviceToken({
    required String token,
    required String platform,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/notifications/device-token'),
        headers: headers,
        body: jsonEncode({'token': token, 'platform': platform}),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<void>> unregisterDeviceToken({String? token}) async {
    final uri = token == null || token.isEmpty
        ? Uri.parse('$baseUrl/notifications/device-token')
        : Uri.parse('$baseUrl/notifications/device-token?token=${Uri.encodeComponent(token)}');
    final res = await _request((headers) => http.delete(uri, headers: headers));
    return parseVoidResult(res);
  }

  static Future<List<Map<String, dynamic>>> listPayrollRuns(String branchId) async {
    final res = await _request(
      (headers) => http.get(Uri.parse('$baseUrl/payroll/runs?branchId=$branchId'), headers: headers),
    );
    if (res != null && res.statusCode == 200) {
      return (jsonDecode(res.body) as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    }
    return [];
  }

  static Future<ApiResult<Map<String, dynamic>>> createPayrollRun({
    required String branchId,
    required DateTime periodStart,
    required DateTime periodEnd,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/payroll/runs'),
        headers: headers,
        body: jsonEncode({
          'branchId': branchId,
          'periodStart': periodStart.toIso8601String().split('T').first,
          'periodEnd': periodEnd.toIso8601String().split('T').first,
        }),
      ),
    );
    if (res != null && (res.statusCode == 200 || res.statusCode == 201)) {
      return ApiResult.success(Map<String, dynamic>.from(jsonDecode(res.body) as Map));
    }
    return res == null
        ? const ApiResult.failure('Network error')
        : ApiResult.failure('Failed to create payroll (${res.statusCode})');
  }

  static Future<ApiResult<void>> approvePayrollRun(String runId) async {
    final res = await _request(
      (headers) => http.post(Uri.parse('$baseUrl/payroll/runs/$runId/approve'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<void>> markPayrollPaid(String runId) async {
    final res = await _request(
      (headers) => http.post(Uri.parse('$baseUrl/payroll/runs/$runId/mark-paid'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<Map<String, dynamic>?> lookupOrCreateCustomer({
    required String phone,
    required String fullName,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/customers/lookup-or-create'),
        headers: headers,
        body: jsonEncode({'phone': phone, 'fullName': fullName}),
      ),
    );
    if (res != null && (res.statusCode == 200 || res.statusCode == 201)) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    return null;
  }

  static Future<AppointmentSummary?> rescheduleAppointment({
    required String appointmentId,
    required DateTime startTime,
    String? barberId,
  }) async {
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/appointments/$appointmentId/reschedule'),
        headers: headers,
        body: jsonEncode({
          'startTime': startTime.toUtc().toIso8601String(),
          if (barberId != null) 'barberId': barberId,
        }),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return AppointmentSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<void>> sendStaffNotification({
    required String message,
    String? customerId,
    String? phone,
    String channel = 'SMS',
    String messageType = 'STAFF_MESSAGE',
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/notifications/send'),
        headers: headers,
        body: jsonEncode({
          'message': message,
          if (customerId != null) 'customerId': customerId,
          if (phone != null) 'phone': phone,
          'channel': channel,
          'messageType': messageType,
        }),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<void>> openCashDrawer({
    required String branchId,
    required double openingBalanceEtb,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/pos/drawer/open'),
        headers: headers,
        body: jsonEncode({'branchId': branchId, 'openingBalanceEtb': openingBalanceEtb}),
      ),
    );
    return parseVoidResult(res);
  }

  static Future<CashDrawerStatus?> getCurrentCashDrawer(String branchId) async {
    final res = await _request(
      (headers) => http.get(
        Uri.parse('$baseUrl/pos/drawer/current?branchId=$branchId'),
        headers: headers,
      ),
    );
    if (res == null || res.statusCode != 200) return null;
    final body = jsonDecode(res.body);
    if (body is Map<String, dynamic>) {
      if (body['open'] == false || body['id'] == null) return null;
      return CashDrawerStatus.fromJson(body);
    }
    return null;
  }

  static Future<ApiResult<CashDrawerStatus>> closeCashDrawer({
    String? drawerId,
    String? branchId,
    required double actualCountEtb,
    String? notes,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/pos/drawer/close'),
        headers: headers,
        body: jsonEncode({
          if (drawerId != null) 'drawerId': drawerId,
          if (branchId != null) 'branchId': branchId,
          'actualCountEtb': actualCountEtb,
          'closingBalanceEtb': actualCountEtb,
          if (notes != null && notes.isNotEmpty) 'notes': notes,
        }),
      ),
    );
    return parseJsonResult(res, CashDrawerStatus.fromJson);
  }

  static Future<ApiResult<CashDrawerStatus>> cashDrawerIn({
    required String drawerId,
    required double amountEtb,
    String? reason,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/pos/drawer/$drawerId/cash-in'),
        headers: headers,
        body: jsonEncode({
          'amountEtb': amountEtb,
          if (reason != null) 'reason': reason,
        }),
      ),
    );
    return parseJsonResult(res, CashDrawerStatus.fromJson);
  }

  static Future<ApiResult<CashDrawerStatus>> cashDrawerOut({
    required String drawerId,
    required double amountEtb,
    String? reason,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/pos/drawer/$drawerId/cash-out'),
        headers: headers,
        body: jsonEncode({
          'amountEtb': amountEtb,
          if (reason != null) 'reason': reason,
        }),
      ),
    );
    return parseJsonResult(res, CashDrawerStatus.fromJson);
  }

  static Future<ApiResult<Supplier>> createSupplier({
    required String name,
    String contactName = '',
    String phone = '',
    String email = '',
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/inventory/procurement/suppliers'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'contactName': contactName,
          'phone': phone,
          'email': email,
        }),
      ),
    );
    return parseJsonResult(res, Supplier.fromJson);
  }

  static Future<PurchaseOrder?> createMultiLinePurchaseOrder({
    required String branchId,
    required String supplierId,
    required List<Map<String, dynamic>> lines,
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/inventory/procurement/orders'),
        headers: headers,
        body: jsonEncode({'branchId': branchId, 'supplierId': supplierId, 'lines': lines}),
      ),
    );
    if (res != null && res.statusCode == 200) {
      return PurchaseOrder.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ErpContext?> getErpContext() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/admin/erp/context'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return ErpContext.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<List<ErpPermissionOption>> getErpPermissionCatalog() async {
    final context = await getErpContext();
    return context?.permissionCatalog ?? [];
  }

  static Future<List<ScheduleDto>> getMyBarberSchedules() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/barbers/me/schedules'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => ScheduleDto.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<List<ScheduleDto>> replaceMyBarberSchedules(List<Map<String, dynamic>> entries) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/barbers/me/schedules'),
        headers: headers,
        body: jsonEncode(entries),
      ),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((s) => ScheduleDto.fromJson(s as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<bool?> getMyBarberAvailability() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/barbers/me/availability'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return data['available'] == true;
    }
    return null;
  }

  static Future<ApiResult<bool>> setMyBarberAvailability(bool available) async {
    final res = await _request(
      (headers) => http.patch(
        Uri.parse('$baseUrl/barbers/me/availability'),
        headers: headers,
        body: jsonEncode({'available': available}),
      ),
    );
    if (res != null && res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      return ApiResult.success(data['available'] == true);
    }
    return ApiResult.failure(errorFromResponse(res), statusCode: res?.statusCode);
  }

  static Future<List<Map<String, String>>> listMyPortfolio() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/barbers/me/portfolio'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list
          .map((e) => Map<String, String>.from((e as Map).map((k, v) => MapEntry(k.toString(), v?.toString() ?? ''))))
          .toList();
    }
    return [];
  }

  static Future<Map<String, String>?> uploadMyPortfolioPhoto({
    required List<int> fileBytes,
    required String fileName,
  }) async {
    try {
      final uri = Uri.parse('$baseUrl/barbers/me/portfolio');
      final request = http.MultipartRequest('POST', uri);
      if (_token != null) request.headers['Authorization'] = 'Bearer $_token';
      request.files.add(http.MultipartFile.fromBytes('file', fileBytes, filename: fileName));
      final streamed = await request.send();
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode == 401 && _refreshToken != null) {
        if (await _tryRefreshToken()) {
          return uploadMyPortfolioPhoto(fileBytes: fileBytes, fileName: fileName);
        }
      }
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body) as Map<String, dynamic>;
        return body.map((k, v) => MapEntry(k, v?.toString() ?? ''));
      }
    } catch (e) {
      developer.log('Error uploading portfolio photo: $e');
    }
    return null;
  }

  static Future<ApiResult<void>> deleteMyPortfolioPhoto(String objectKey) async {
    final res = await _request(
      (headers) => http.delete(
        Uri.parse('$baseUrl/barbers/me/portfolio?objectKey=${Uri.encodeComponent(objectKey)}'),
        headers: headers,
      ),
    );
    return parseVoidResult(res);
  }

  static Future<List<BarberScheduleBreak>> getMyBarberBreaks() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/barbers/me/breaks'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((b) => BarberScheduleBreak.fromJson(b as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<BarberScheduleBreak>> addMyBarberBreak({
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    String label = '',
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/barbers/me/breaks'),
        headers: headers,
        body: jsonEncode({
          'dayOfWeek': dayOfWeek,
          'startTime': startTime,
          'endTime': endTime,
          'label': label,
        }),
      ),
    );
    return parseJsonResult(res, BarberScheduleBreak.fromJson);
  }

  static Future<ApiResult<void>> deleteMyBarberBreak(String breakId) async {
    final res = await _request((headers) => http.delete(Uri.parse('$baseUrl/barbers/me/breaks/$breakId'), headers: headers));
    return parseVoidResult(res);
  }

  static Future<List<BarberTimeOff>> getMyBarberTimeOff() async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/barbers/me/time-off'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((t) => BarberTimeOff.fromJson(t as Map<String, dynamic>)).toList();
    }
    return [];
  }

  static Future<ApiResult<BarberTimeOff>> addMyBarberTimeOff({
    required DateTime startDate,
    required DateTime endDate,
    String reason = '',
  }) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/barbers/me/time-off'),
        headers: headers,
        body: jsonEncode({
          'startDate': startDate.toIso8601String().split('T').first,
          'endDate': endDate.toIso8601String().split('T').first,
          'reason': reason,
        }),
      ),
    );
    return parseJsonResult(res, BarberTimeOff.fromJson);
  }

  static Future<ApiResult<void>> deleteMyBarberTimeOff(String timeOffId) async {
    final res = await _request(
      (headers) => http.delete(Uri.parse('$baseUrl/barbers/me/time-off/$timeOffId'), headers: headers),
    );
    return parseVoidResult(res);
  }

  static Future<ApiResult<ErpRoleSummary>> updateErpRole({
    required String roleId,
    required String name,
    String description = '',
    required List<String> permissionCodes,
  }) async {
    final res = await _request(
      (headers) => http.put(
        Uri.parse('$baseUrl/admin/erp/roles/$roleId'),
        headers: headers,
        body: jsonEncode({
          'name': name,
          'description': description,
          'permissionCodes': permissionCodes,
        }),
      ),
    );
    return parseJsonResult(res, ErpRoleSummary.fromJson);
  }

  static Future<List<Map<String, dynamic>>?> submitOfflineBatch(List<Map<String, dynamic>> operations) async {
    final res = await _request(
      (headers) => http.post(
        Uri.parse('$baseUrl/offline/operations/batch'),
        headers: headers,
        body: jsonEncode(operations),
      ),
    );
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    return null;
  }

  static Future<AppointmentSummary?> getAppointmentTimeline(String appointmentId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/appointments/$appointmentId/timeline'), headers: headers));
    if (res != null && res.statusCode == 200) {
      return AppointmentSummary.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    }
    return null;
  }

  static Future<ApiResult<AppointmentSummary>> markAppointmentArrived(String appointmentId) async {
    final res = await _request((headers) => http.post(Uri.parse('$baseUrl/appointments/$appointmentId/arrive'), headers: headers));
    return parseJsonResult(res, AppointmentSummary.fromJson);
  }

  static Future<ApiResult<AppointmentSummary>> startAppointmentService(String appointmentId) async {
    final res = await _request((headers) => http.post(Uri.parse('$baseUrl/appointments/$appointmentId/start'), headers: headers));
    return parseJsonResult(res, AppointmentSummary.fromJson);
  }

  static Future<ApiResult<AppointmentSummary>> completeAppointmentService(String appointmentId) async {
    final res = await _request((headers) => http.post(Uri.parse('$baseUrl/appointments/$appointmentId/complete'), headers: headers));
    return parseJsonResult(res, AppointmentSummary.fromJson);
  }

  static Future<List<AppointmentSummary>> getBarberTimeline(String barberId) async {
    final res = await _request((headers) => http.get(Uri.parse('$baseUrl/appointments/barbers/$barberId/timeline'), headers: headers));
    if (res != null && res.statusCode == 200) {
      final list = jsonDecode(res.body) as List<dynamic>;
      return list.map((a) => AppointmentSummary.fromJson(a as Map<String, dynamic>)).toList();
    }
    return [];
  }
}


