import 'package:intl/intl.dart';

/// Single place for Ethiopian Birr formatting so every screen agrees on
/// grouping, decimals and the "ETB" suffix.
///
/// `formatEtb(12500)` → `12,500 ETB`
/// `formatEtb(12500.5)` → `12,500.50 ETB`
/// `formatEtb(12500, compact: true)` → `12.5K ETB`
String formatEtb(num? amount, {bool compact = false, bool withSuffix = true}) {
  final value = (amount ?? 0).toDouble();
  final String number;
  if (compact && value.abs() >= 10000) {
    number = NumberFormat.compact(locale: 'en').format(value);
  } else {
    final hasCents = (value - value.truncateToDouble()).abs() >= 0.005;
    number = NumberFormat(hasCents ? '#,##0.00' : '#,##0', 'en').format(value);
  }
  return withSuffix ? '$number ETB' : number;
}

/// Signed variant for ledgers: `+250 ETB` / `−250 ETB`.
String formatEtbSigned(num amount) {
  final sign = amount < 0 ? '−' : '+';
  return '$sign${formatEtb(amount.abs())}';
}

/// Parses user-typed amounts ("1,200", "1200.50", " 300 ") into a double, or null if invalid.
double? parseEtb(String raw) {
  final cleaned = raw.replaceAll(',', '').replaceAll('ETB', '').trim();
  if (cleaned.isEmpty) return null;
  final v = double.tryParse(cleaned);
  if (v == null || v.isNaN || v.isInfinite || v < 0) return null;
  return v;
}
