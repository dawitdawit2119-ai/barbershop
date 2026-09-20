import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/kemekem_theme.dart';

class KCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? color;
  final bool light;

  const KCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.color,
    this.light = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color ?? (light ? KemekemColors.cardLight : KemekemColors.surfaceElevated),
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        border: Border.all(color: light ? Colors.transparent : KemekemColors.border.withValues(alpha: 0.6)),
        boxShadow: light
            ? [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 24, offset: const Offset(0, 8))]
            : null,
      ),
      child: child,
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap?.call();
        },
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        child: content,
      ),
    );
  }
}

class KPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final bool inverted;
  final IconData? icon;

  const KPrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.loading = false,
    this.inverted = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: ElevatedButton(
        onPressed: loading
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed?.call();
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: inverted ? KemekemColors.goldBright : KemekemColors.textPrimary,
          foregroundColor: Colors.black,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.md)),
        ),
        child: loading
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ],
              ),
      ),
    );
  }
}

class KSearchBar extends StatelessWidget {
  final String hint;
  final VoidCallback? onTap;
  final TextEditingController? controller;

  const KSearchBar({super.key, this.hint = 'Search barbershops…', this.onTap, this.controller});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (onTap != null) {
          HapticFeedback.lightImpact();
          onTap!.call();
        }
      },
      child: AbsorbPointer(
        absorbing: onTap != null,
        child: TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Icons.search, color: KemekemColors.textMuted),
            filled: true,
            fillColor: KemekemColors.surfaceElevated,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill), borderSide: BorderSide.none),
          ),
        ),
      ),
    );
  }
}

class KChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const KChip({super.key, required this.label, this.selected = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap?.call();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? KemekemColors.textPrimary : KemekemColors.surfaceElevated,
          borderRadius: BorderRadius.circular(KemekemRadii.pill),
          border: Border.all(color: selected ? KemekemColors.textPrimary : KemekemColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.black : KemekemColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}

class KSectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;

  const KSectionHeader({super.key, required this.title, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: kemekemDisplay(context, size: 20, weight: FontWeight.w700)),
        if (action != null)
          TextButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              onAction?.call();
            },
            child: Text(action!, style: const TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}

void showKemekemToast(
  BuildContext context, {
  required String message,
  String? title,
  bool isError = false,
  IconData? icon,
}) {
  HapticFeedback.mediumImpact();
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      elevation: 8,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KemekemRadii.md),
        side: BorderSide(
          color: isError ? KemekemColors.error.withValues(alpha: 0.8) : KemekemColors.goldBright.withValues(alpha: 0.6),
          width: 1.2,
        ),
      ),
      backgroundColor: isError ? const Color(0xFF261212) : const Color(0xFF1C1917),
      content: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isError ? KemekemColors.error.withValues(alpha: 0.2) : KemekemColors.goldBright.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon ?? (isError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded),
              color: isError ? KemekemColors.error : KemekemColors.goldBright,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Text(
                    title,
                    style: TextStyle(
                      color: isError ? const Color(0xFFFF8A8A) : KemekemColors.goldBright,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                Text(
                  message,
                  style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.3),
                ),
              ],
            ),
          ),
        ],
      ),
      duration: Duration(seconds: isError ? 5 : 3),
    ),
  );
}

