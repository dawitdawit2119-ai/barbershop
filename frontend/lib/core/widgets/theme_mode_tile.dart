import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/kemekem_theme.dart';
import 'k_layouts.dart';

/// Shared "Appearance" setting: light / dark / system, as a three-way segmented control
/// inside the same bento-tile shell used by the rest of account settings.
class ThemeModeTile extends StatelessWidget {
  const ThemeModeTile({super.key});

  String _label(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'Auto';
    }
  }

  IconData _icon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return Icons.light_mode_rounded;
      case ThemeMode.dark:
        return Icons.dark_mode_rounded;
      case ThemeMode.system:
        return Icons.brightness_auto_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<KemekemThemeController>();

    return KBentoTile(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.palette_outlined, color: KemekemColors.goldBright),
              const SizedBox(width: 14),
              const Text('Appearance', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: ThemeMode.values.map((mode) {
              final selected = controller.themeMode == mode;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: mode != ThemeMode.values.last ? 8 : 0),
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: '${_label(mode)} theme',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(KemekemRadii.sm),
                        onTap: () => context.read<KemekemThemeController>().setThemeMode(mode),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: selected ? KemekemColors.goldBright.withValues(alpha: 0.15) : Colors.transparent,
                            borderRadius: BorderRadius.circular(KemekemRadii.sm),
                            border: Border.all(
                              color: selected ? KemekemColors.goldBright : KemekemColors.border,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              Icon(
                                _icon(mode),
                                size: 20,
                                color: selected ? KemekemColors.goldBright : KemekemColors.textMuted,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _label(mode),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                  color: selected ? KemekemColors.goldBright : KemekemColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
