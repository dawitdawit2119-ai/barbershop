/// Converts transport / server failures into copy a customer or barber can act on.
/// Developer hints (ports, Docker, stack traces) never reach the UI; log those instead.
class UserMessages {
  UserMessages._();

  static const cannotConnect = "Can't connect right now. Check your internet connection and try again.";
  static const sessionExpired = 'Your session has expired. Please sign in again.';
  static const genericFailure = 'Something went wrong. Please try again.';
  static const offlineQueued = "You're offline — this action will sync when you reconnect.";

  /// Strips developer-oriented text that the API layer or exceptions might include.
  static String friendly(String? raw, {String fallback = genericFailure}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final lower = raw.toLowerCase();
    if (lower.contains('socketexception') ||
        lower.contains('clientexception') ||
        lower.contains('timeoutexception') ||
        lower.contains('connection refused') ||
        lower.contains('failed host lookup') ||
        lower.contains('network error') ||
        lower.contains('cannot reach') ||
        lower.contains('make up') ||
        lower.contains('boot-backend')) {
      return cannotConnect;
    }
    if (lower.contains('401') || lower.contains('unauthori')) {
      return sessionExpired;
    }
    // Raw exception dumps are never useful to end users.
    if (lower.startsWith('exception:') || lower.contains('stacktrace') || raw.length > 200) {
      return fallback;
    }
    return raw;
  }
}
