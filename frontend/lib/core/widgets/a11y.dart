/// Accessibility helpers shared across all three shells.
///
/// Conventions used throughout the app (apply these when touching a screen):
/// - Every `IconButton` gets a `tooltip` (it doubles as the Semantics label read by
///   TalkBack/VoiceOver — without it, screen readers announce nothing useful).
/// - Every custom tappable (a `GestureDetector`/`InkWell` on a shape that isn't already a
///   labeled widget like `ListTile` or `TextButton`) is wrapped in [KTapTarget] or an explicit
///   `Semantics(button: true, label: ...)`.
/// - Minimum tap target is 44x44 logical pixels (iOS HIG / Material minimum); [KTapTarget]
///   enforces this automatically via `kMinTapExtent`.
/// - Status changes that aren't obviously visual (queue position, sync state, form errors)
///   use `Semantics(liveRegion: true)` so a screen reader announces the update.
library;

import 'package:flutter/material.dart';

const double kMinTapExtent = 44.0;

/// Wraps a custom tappable widget with a Semantics button label and a guaranteed minimum
/// touch target, without changing its visual size (the tap area can be larger than the visual
/// widget via padding/constraints).
class KTapTarget extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String label;
  final String? hint;
  final bool enabled;

  const KTapTarget({
    super.key,
    required this.child,
    required this.onTap,
    required this.label,
    this.hint,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled && onTap != null,
      label: label,
      hint: hint,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: kMinTapExtent, minHeight: kMinTapExtent),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// Announces a transient status change to screen readers (e.g. "Synced 2 actions", "Your turn"),
/// without requiring a visible toast. Wrap the widget whose content just changed.
class KLiveAnnouncement extends StatelessWidget {
  final Widget child;
  final String? announcement;

  const KLiveAnnouncement({super.key, required this.child, this.announcement});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: announcement,
      child: child,
    );
  }
}
