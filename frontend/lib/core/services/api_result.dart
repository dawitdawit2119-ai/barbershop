import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiResult<T> {
  final T? data;
  final String? error;
  final int? statusCode;

  const ApiResult.success(this.data) : error = null, statusCode = null;
  const ApiResult.failure(this.error, {this.statusCode}) : data = null;

  bool get isSuccess => error == null;

  /// True when the request never reached the server (no connectivity, timeout, DNS failure).
  /// Callers use this to decide between "queue for offline replay" and "show the server's answer".
  bool get isNetworkError => !isSuccess && statusCode == null;

  /// True when the server rejected the request (4xx/5xx). Never queue these for replay.
  bool get isServerRejection => !isSuccess && statusCode != null;
}

String errorFromResponse(http.Response? response) {
  if (response == null) {
    return 'Network error — check your connection and try again';
  }

  if (response.statusCode >= 200 && response.statusCode < 300) {
    return 'Unexpected empty response';
  }

  try {
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      final message = decoded['message'];
      if (message is String && message.isNotEmpty) return _sanitizeErrorMessage(message);

      final fields = decoded['fields'];
      if (fields is Map) {
        final parts = fields.entries
            .map((e) => '${e.key}: ${e.value}')
            .toList();
        if (parts.isNotEmpty) return _sanitizeErrorMessage(parts.join('\n'));
      }

      final error = decoded['error'];
      if (error is String && error.isNotEmpty) return _sanitizeErrorMessage(error);
    }
  } catch (_) {
    // Fall through to status-based message.
  }

  if (response.body.isNotEmpty && response.body.length < 200) {
    return _sanitizeErrorMessage(response.body);
  }

  return 'Request failed (${response.statusCode})';
}

String _sanitizeErrorMessage(String msg) {
  if (msg.contains('appointments_no_barber_overlap') || msg.contains('exclusion constraint')) {
    return 'Selected time slot is already booked for this barber. Please pick another time slot.';
  }
  if (msg.contains('DataIntegrityViolationException') || msg.contains('could not execute statement') || msg.contains('SQLState')) {
    return 'Selected time slot is no longer available. Please select another time.';
  }
  return msg;
}


ApiResult<T> parseJsonResult<T>(
  http.Response? response,
  T Function(Map<String, dynamic> json) parser,
) {
  if (response == null) {
    return ApiResult.failure(errorFromResponse(null));
  }
  if (response.statusCode >= 200 && response.statusCode < 300) {
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return ApiResult.success(parser(json));
    } catch (_) {
      return ApiResult.failure('Invalid response from server', statusCode: response.statusCode);
    }
  }
  return ApiResult.failure(errorFromResponse(response), statusCode: response.statusCode);
}

ApiResult<void> parseVoidResult(http.Response? response) {
  if (response == null) {
    return const ApiResult.failure('Network error — check your connection and try again');
  }
  if (response.statusCode >= 200 && response.statusCode < 300) {
    return const ApiResult.success(null);
  }
  return ApiResult.failure(errorFromResponse(response), statusCode: response.statusCode);
}
