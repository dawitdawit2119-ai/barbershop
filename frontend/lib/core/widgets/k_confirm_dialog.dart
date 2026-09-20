import 'package:flutter/material.dart';
import '../theme/kemekem_theme.dart';

/// Shared confirmation dialog for irreversible actions (leave queue, cancel, delete, no-show).
///
/// Returns `true` only when the user explicitly confirms. Use [destructive] for actions that
/// discard data so the confirm button reads as a warning rather than the primary gold action.
Future<bool> showKConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
  IconData? icon,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) {
      final confirmColor = destructive ? Colors.redAccent : KemekemColors.goldBright;
      return AlertDialog(
        backgroundColor: KemekemColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: confirmColor, size: 22),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        content: Text(message, style: const TextStyle(color: Colors.white70, height: 1.4)),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
            child: Text(cancelLabel, style: const TextStyle(color: Colors.white70)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: confirmColor,
              foregroundColor: destructive ? Colors.white : Colors.black,
              minimumSize: const Size(96, 44),
            ),
            child: Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
