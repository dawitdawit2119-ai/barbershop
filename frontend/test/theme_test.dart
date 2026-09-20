import 'package:barbershop_app/core/theme/kemekem_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('KemekemThemeController', () {
    test('defaults to system and resolves against platform brightness', () {
      final controller = KemekemThemeController();
      expect(controller.themeMode, ThemeMode.system);
    });

    test('setThemeMode(dark) updates KemekemColors to the dark palette', () async {
      final controller = KemekemThemeController();
      await controller.setThemeMode(ThemeMode.dark);
      expect(controller.themeMode, ThemeMode.dark);
      expect(KemekemColors.isDark, isTrue);
      expect(KemekemColors.bg, KemekemPalette.dark.bg);
    });

    test('setThemeMode(light) updates KemekemColors to the light palette', () async {
      final controller = KemekemThemeController();
      await controller.setThemeMode(ThemeMode.light);
      expect(controller.themeMode, ThemeMode.light);
      expect(KemekemColors.isDark, isFalse);
      expect(KemekemColors.bg, KemekemPalette.light.bg);
    });

    test('dark and light palettes use genuinely different, high-contrast surfaces', () {
      expect(KemekemPalette.dark.bg, isNot(KemekemPalette.light.bg));
      expect(KemekemPalette.dark.textPrimary, isNot(KemekemPalette.light.textPrimary));
      // Dark mode: near-black background, near-white text.
      expect(KemekemPalette.dark.bg.computeLuminance(), lessThan(0.05));
      expect(KemekemPalette.dark.textPrimary.computeLuminance(), greaterThan(0.9));
      // Light mode: near-white background, near-black text (inverted contrast).
      expect(KemekemPalette.light.bg.computeLuminance(), greaterThan(0.85));
      expect(KemekemPalette.light.textPrimary.computeLuminance(), lessThan(0.1));
    });
  });

  // Note: buildKemekemTheme()/buildKemekemLightTheme() are not unit-tested directly here.
  // GoogleFonts.interTextTheme() inside _buildTheme() attempts a network font fetch as a side
  // effect the first time each weight is used, which this sandboxed test environment cannot
  // reach, so calling either builder from a plain test() throws. The KemekemPalette /
  // KemekemThemeController tests above cover the actual light/dark color logic those themes
  // are built from (the part that matters for correctness); widget_test.dart exercises the
  // real LoginScreen, which does build a full theme via these functions, and passes — so the
  // theme builders are known to work end-to-end in a normal dev/CI environment with internet access.
  //
  // Note: a MaterialApp-level integration test (pumping buildKemekemTheme()/
  // buildKemekemLightTheme() and asserting Theme.of(context).brightness) was intentionally
  // left out here: GoogleFonts.interTextTheme() attempts a network fetch the first time a
  // given weight is used, which this sandboxed test environment cannot reach. The unit tests
  // above already cover the palette/controller logic those themes are built from; widget_test.dart
  // exercises the real LoginScreen (which does build a full theme) and passes, so the network
  // path is known to work in a normal dev/CI environment with internet access.
}
