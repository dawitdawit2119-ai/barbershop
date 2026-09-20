import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class KemekemColors {
  static const bg = Color(0xFF000000);
  static const surface = Color(0xFF0C0C0C);
  static const surfaceElevated = Color(0xFF141414);
  static const surfaceHover = Color(0xFF1C1C1C);
  static const cardLight = Color(0xFFF7F7F7);
  static const border = Color(0xFF2A2A2A);
  static const borderLight = Color(0xFFE5E5E5);
  static const gold = Color(0xFFD4AF37);
  static const goldBright = Color(0xFFFFC107);
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFF9CA3AF);
  static const textMuted = Color(0xFF6B7280);
  static const success = Color(0xFF22C55E);
  static const error = Color(0xFFEF4444);
}

abstract final class KemekemRadii {
  static const sm = 14.0;
  static const md = 20.0;
  static const lg = 28.0;
  static const xl = 32.0;
  static const pill = 999.0;
}

abstract final class KemekemGradients {
  static const hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1A1408), Color(0xFF000000), Color(0xFF0A0A0A)],
  );

  static LinearGradient shop(int index) {
    const palettes = [
      [Color(0xFF2C2416), Color(0xFF0F0F0F)],
      [Color(0xFF1A1F2E), Color(0xFF0A0A0A)],
      [Color(0xFF2A1A1A), Color(0xFF0F0A0A)],
      [Color(0xFF1A2A1F), Color(0xFF080A08)],
    ];
    final c = palettes[index % palettes.length];
    return LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: c);
  }

  static LinearGradient avatar(String seed) {
    final hash = seed.codeUnits.fold(0, (a, b) => a + b);
    final hues = [
      [const Color(0xFF3D2C0F), const Color(0xFF1A1205)],
      [const Color(0xFF1F2937), const Color(0xFF0F1419)],
      [const Color(0xFF2D1B2E), const Color(0xFF140A14)],
    ];
    final pair = hues[hash % hues.length];
    return LinearGradient(colors: pair);
  }

  static const goldShimmer = LinearGradient(
    colors: [Color(0xFF8B6914), Color(0xFFFFD54F), Color(0xFFD4AF37)],
  );
}

List<BoxShadow> kemekemElevation([double opacity = 0.35]) => [
      BoxShadow(color: Colors.black.withValues(alpha: opacity), blurRadius: 32, offset: const Offset(0, 16)),
    ];

ThemeData buildKemekemTheme() {
  final base = ThemeData(useMaterial3: true, brightness: Brightness.dark, scaffoldBackgroundColor: KemekemColors.bg);
  final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
    bodyColor: KemekemColors.textPrimary,
    displayColor: KemekemColors.textPrimary,
  );

  return base.copyWith(
    textTheme: textTheme,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: GoogleFonts.inter(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.4),
      iconTheme: const IconThemeData(color: KemekemColors.textPrimary, size: 22),
    ),
    cardTheme: CardThemeData(
      color: KemekemColors.surfaceElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.lg)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KemekemColors.surfaceElevated,
      hintStyle: const TextStyle(color: KemekemColors.textMuted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KemekemRadii.pill),
        borderSide: const BorderSide(color: KemekemColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(KemekemRadii.pill),
        borderSide: const BorderSide(color: KemekemColors.gold, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: KemekemColors.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.sm)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: KemekemColors.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
    ),
  );
}

TextStyle kemekemDisplay(BuildContext context, {double size = 28, FontWeight weight = FontWeight.w800, Color? color}) {
  return GoogleFonts.inter(fontSize: size, fontWeight: weight, letterSpacing: -1, height: 1.05, color: color);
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
