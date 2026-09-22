import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:shared_preferences/shared_preferences.dart';

/// Semantic color roles for the Kemekem brand, defined once and resolved per [Brightness].
///
/// [KemekemColors] (below) exposes these as static getters that always reflect the
/// *currently active* theme, so the ~700 existing `KemekemColors.xxx` call sites across the
/// app keep working unchanged as the user switches between dark and light mode — no per-call-site
/// `Theme.of(context)` lookup required. The getters are intentionally **not** `const`: call sites
/// that referenced them inside a `const` expression (`const TextStyle(color: KemekemColors.gold)`)
/// were converted to non-const as part of adding light mode, since a value that can change at
/// runtime can never be a compile-time constant.
@immutable
class KemekemPalette extends ThemeExtension<KemekemPalette> {
  final Color bg;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceHover;
  final Color cardLight;
  final Color border;
  final Color borderLight;
  final Color gold;
  final Color goldBright;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color error;
  final Color warning;
  final Color info;
  final Brightness brightness;

  const KemekemPalette({
    required this.bg,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHover,
    required this.cardLight,
    required this.border,
    required this.borderLight,
    required this.gold,
    required this.goldBright,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.error,
    required this.warning,
    required this.info,
    required this.brightness,
  });

  static const dark = KemekemPalette(
    bg: Color(0xFF000000),
    surface: Color(0xFF0C0C0C),
    surfaceElevated: Color(0xFF141414),
    surfaceHover: Color(0xFF1C1C1C),
    cardLight: Color(0xFFF7F7F7),
    border: Color(0xFF2A2A2A),
    borderLight: Color(0xFFE5E5E5),
    gold: Color(0xFFD4AF37),
    goldBright: Color(0xFFFFC107),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFF9CA3AF),
    textMuted: Color(0xFF6B7280),
    success: Color(0xFF22C55E),
    error: Color(0xFFEF4444),
    warning: Color(0xFFF59E0B),
    info: Color(0xFF3B82F6),
    brightness: Brightness.dark,
  );

  /// Same brand identity (black/gold), re-balanced for light surfaces: gold darkens for
  /// contrast on white, "cardLight"/"borderLight" invert to serve as the *dark* accent
  /// surfaces that dark mode used them for (e.g. a boarding-pass panel on the booking flow).
  static const light = KemekemPalette(
    bg: Color(0xFFFAFAF8),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFFFFFF),
    surfaceHover: Color(0xFFF2F1EC),
    cardLight: Color(0xFF141414),
    border: Color(0xFFE1DFD6),
    borderLight: Color(0xFF2A2A2A),
    gold: Color(0xFFB8860B),
    goldBright: Color(0xFF9A6B00),
    textPrimary: Color(0xFF14120E),
    textSecondary: Color(0xFF57534E),
    textMuted: Color(0xFF8A8578),
    success: Color(0xFF16803C),
    error: Color(0xFFDC2626),
    warning: Color(0xFFB45309),
    info: Color(0xFF1D4ED8),
    brightness: Brightness.light,
  );

  @override
  KemekemPalette copyWith({
    Color? bg,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceHover,
    Color? cardLight,
    Color? border,
    Color? borderLight,
    Color? gold,
    Color? goldBright,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? success,
    Color? error,
    Color? warning,
    Color? info,
    Brightness? brightness,
  }) {
    return KemekemPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHover: surfaceHover ?? this.surfaceHover,
      cardLight: cardLight ?? this.cardLight,
      border: border ?? this.border,
      borderLight: borderLight ?? this.borderLight,
      gold: gold ?? this.gold,
      goldBright: goldBright ?? this.goldBright,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      error: error ?? this.error,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      brightness: brightness ?? this.brightness,
    );
  }

  @override
  KemekemPalette lerp(ThemeExtension<KemekemPalette>? other, double t) {
    if (other is! KemekemPalette) return this;
    return KemekemPalette(
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceHover: Color.lerp(surfaceHover, other.surfaceHover, t)!,
      cardLight: Color.lerp(cardLight, other.cardLight, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderLight: Color.lerp(borderLight, other.borderLight, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      goldBright: Color.lerp(goldBright, other.goldBright, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      error: Color.lerp(error, other.error, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
      brightness: t < 0.5 ? brightness : other.brightness,
    );
  }
}

/// Tracks which palette is active right now, updated by [KemekemThemeController] whenever the
/// user (or the OS, in system mode) changes brightness. [KemekemColors] reads this directly so
/// static, non-const call sites resolve to the live palette without a `BuildContext`.
final ValueNotifier<KemekemPalette> _activePalette = ValueNotifier(KemekemPalette.dark);

/// Static, context-free color roles. Deliberately **not** const: the values follow
/// [_activePalette], which changes when the user switches theme mode. Every call site that
/// previously wrote `const TextStyle(color: KemekemColors.gold)` must drop the `const` — the
/// analyzer enforces this (a non-const getter cannot appear in a const expression).
abstract final class KemekemColors {
  static Color get bg => _activePalette.value.bg;
  static Color get surface => _activePalette.value.surface;
  static Color get surfaceElevated => _activePalette.value.surfaceElevated;
  static Color get surfaceHover => _activePalette.value.surfaceHover;
  static Color get cardLight => _activePalette.value.cardLight;
  static Color get border => _activePalette.value.border;
  static Color get borderLight => _activePalette.value.borderLight;
  static Color get gold => _activePalette.value.gold;
  static Color get goldBright => _activePalette.value.goldBright;
  static Color get textPrimary => _activePalette.value.textPrimary;
  static Color get textSecondary => _activePalette.value.textSecondary;
  static Color get textMuted => _activePalette.value.textMuted;
  static Color get success => _activePalette.value.success;
  static Color get error => _activePalette.value.error;
  static Color get warning => _activePalette.value.warning;
  static Color get info => _activePalette.value.info;

  static bool get isDark => _activePalette.value.brightness == Brightness.dark;
}

/// Context-aware alternative to [KemekemColors], for the (much smaller) set of places that
/// already have a [BuildContext] handy and prefer the normal Flutter theming pattern.
extension KemekemThemeContext on BuildContext {
  KemekemPalette get palette =>
      Theme.of(this).extension<KemekemPalette>() ?? _activePalette.value;
}

abstract final class KemekemRadii {
  static const sm = 14.0;
  static const md = 20.0;
  static const lg = 28.0;
  static const xl = 32.0;
  static const pill = 999.0;
}

abstract final class KemekemGradients {
  static LinearGradient get hero => KemekemColors.isDark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1A1408), Color(0xFF000000), Color(0xFF0A0A0A)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF8E1), Color(0xFFFAFAF8), Color(0xFFF2F1EC)],
        );

  static LinearGradient shop(int index) {
    final darkPalettes = [
      [const Color(0xFF2C2416), const Color(0xFF0F0F0F)],
      [const Color(0xFF1A1F2E), const Color(0xFF0A0A0A)],
      [const Color(0xFF2A1A1A), const Color(0xFF0F0A0A)],
      [const Color(0xFF1A2A1F), const Color(0xFF080A08)],
    ];
    final lightPalettes = [
      [const Color(0xFFFCEFC7), const Color(0xFFF7F1E3)],
      [const Color(0xFFE3E9F5), const Color(0xFFF2F4F8)],
      [const Color(0xFFF6E2E2), const Color(0xFFFAF0F0)],
      [const Color(0xFFE1EFE3), const Color(0xFFF0F7F1)],
    ];
    final palettes = KemekemColors.isDark ? darkPalettes : lightPalettes;
    final c = palettes[index % palettes.length];
    return LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c);
  }

  static LinearGradient avatar(String seed) {
    final hash = seed.codeUnits.fold(0, (a, b) => a + b);
    final darkHues = [
      [const Color(0xFF3D2C0F), const Color(0xFF1A1205)],
      [const Color(0xFF1F2937), const Color(0xFF0F1419)],
      [const Color(0xFF2D1B2E), const Color(0xFF140A14)],
    ];
    final lightHues = [
      [const Color(0xFFFCE7B4), const Color(0xFFF6E6C8)],
      [const Color(0xFFDCE4F0), const Color(0xFFEDF1F8)],
      [const Color(0xFFF0DCEC), const Color(0xFFF8EDF6)],
    ];
    final hues = KemekemColors.isDark ? darkHues : lightHues;
    final pair = hues[hash % hues.length];
    return LinearGradient(colors: pair);
  }

  static const goldShimmer = LinearGradient(
    colors: [Color(0xFF8B6914), Color(0xFFFFD54F), Color(0xFFD4AF37)],
  );
}

List<BoxShadow> kemekemElevation([double opacity = 0.35]) => [
      BoxShadow(
        color: Colors.black.withValues(alpha: KemekemColors.isDark ? opacity : opacity * 0.4),
        blurRadius: 32,
        offset: const Offset(0, 16),
      ),
    ];

ThemeData _buildTheme(KemekemPalette palette) {
  final base = ThemeData(
    useMaterial3: true,
    brightness: palette.brightness,
    scaffoldBackgroundColor: palette.bg,
    colorScheme: palette.brightness == Brightness.dark
        ? ColorScheme.fromSeed(seedColor: palette.gold, brightness: Brightness.dark, surface: palette.surface)
        : ColorScheme.fromSeed(seedColor: palette.gold, brightness: Brightness.light, surface: palette.surface),
  );
  final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
    bodyColor: palette.textPrimary,
    displayColor: palette.textPrimary,
  );

  return base.copyWith(
    extensions: [palette],
    textTheme: textTheme,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.inter(
          fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: palette.textPrimary),
      iconTheme: IconThemeData(color: palette.textPrimary, size: 22),
    ),
    cardTheme: CardThemeData(
      color: palette.surfaceElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.lg)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surfaceElevated,
      hintStyle: TextStyle(color: palette.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KemekemRadii.pill),
        borderSide: BorderSide(color: palette.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KemekemRadii.pill),
        borderSide: BorderSide(color: palette.gold, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: palette.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.sm)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.lg)),
    ),
    dividerTheme: DividerThemeData(color: palette.border, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? palette.goldBright : null),
      trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? palette.gold.withValues(alpha: 0.5) : null),
    ),
  );
}

ThemeData buildKemekemTheme() => _buildTheme(KemekemPalette.dark);
ThemeData buildKemekemLightTheme() => _buildTheme(KemekemPalette.light);

TextStyle kemekemDisplay(BuildContext context, {double size = 28, FontWeight weight = FontWeight.w800, Color? color}) {
  return GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: -1,
    height: 1.05,
    color: color ?? KemekemColors.textPrimary,
  );
}

TextStyle kemekemLabel({double size = 11, Color? color, double spacing = 1.4}) {
  return GoogleFonts.inter(
    fontSize: size,
    fontWeight: FontWeight.w600,
    letterSpacing: spacing,
    color: color ?? KemekemColors.textMuted,
  );
}

String displayNameFromEmail(String email) {
  final local = email.split('@').first;
  if (local.isEmpty) return 'Guest';
  return local[0].toUpperCase() + local.substring(1);
}

/// Owns the app's [ThemeMode] and keeps [KemekemColors] in sync with it.
///
/// Register once above [MaterialApp] with a [ChangeNotifierProvider.value] and read
/// `context.watch<KemekemThemeController>().themeMode` in the `MaterialApp.themeMode` field.
/// Persists the choice per device (not per account, so it survives logout) and defaults to
/// following the OS setting.
class KemekemThemeController extends ChangeNotifier {
  static const _prefsKey = 'theme_mode';

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get themeMode => _mode;

  bool get isDark => _resolvedBrightness() == Brightness.dark;

  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefsKey);
      if (saved != null) {
        _mode = ThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => ThemeMode.system);
      }
    } catch (_) {
      // Preferences unavailable: stay on system default.
    }
    _syncActivePalette();
    notifyListeners();
  }

  /// Call once at startup (before first frame ideally) and again whenever the OS brightness
  /// changes while in [ThemeMode.system], so [KemekemColors] tracks it even without a rebuild.
  void updatePlatformBrightness(Brightness platformBrightness) {
    if (_mode != ThemeMode.system) return;
    _syncActivePalette(platformBrightness: platformBrightness);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    _syncActivePalette();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, mode.name);
    } catch (_) {
      // Best effort; the in-memory choice still applies for this session.
    }
  }

  Brightness _resolvedBrightness({Brightness? platformBrightness}) {
    switch (_mode) {
      case ThemeMode.dark:
        return Brightness.dark;
      case ThemeMode.light:
        return Brightness.light;
      case ThemeMode.system:
        return platformBrightness ??
            WidgetsBinding.instance.platformDispatcher.platformBrightness;
    }
  }

  void _syncActivePalette({Brightness? platformBrightness}) {
    final brightness = _resolvedBrightness(platformBrightness: platformBrightness);
    _activePalette.value = brightness == Brightness.dark ? KemekemPalette.dark : KemekemPalette.light;
  }
}
