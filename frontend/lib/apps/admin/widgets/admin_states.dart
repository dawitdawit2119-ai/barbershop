import 'package:flutter/material.dart';
import '../../../core/theme/kemekem_theme.dart';
import '../../../core/utils/user_messages.dart';

/// Full-area failure state with a retry button. Every admin `_load` renders this
/// instead of leaving a spinner running when the request fails.
class AdminErrorState extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;

  const AdminErrorState({super.key, required this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 44, color: KemekemColors.textMuted),
            const SizedBox(height: 14),
            Text(
              UserMessages.friendly(message),
              textAlign: TextAlign.center,
              style: TextStyle(color: KemekemColors.textSecondary, fontSize: 14, height: 1.4),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: KemekemColors.goldBright,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(120, 44),
                ),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shown while the branch list is still resolving or when no branch is selected,
/// so screens never call branch-scoped endpoints with an empty id.
class AdminBranchRequiredState extends StatelessWidget {
  final bool loading;

  const AdminBranchRequiredState({super.key, this.loading = false});

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Center(child: CircularProgressIndicator(color: KemekemColors.goldBright));
    }
    return Center(
      child: Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.store_outlined, size: 44, color: KemekemColors.textMuted),
            SizedBox(height: 14),
            Text('Select a branch', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            SizedBox(height: 8),
            Text(
              'Pick a branch in the Branches module to load this screen.',
              textAlign: TextAlign.center,
              style: TextStyle(color: KemekemColors.textMuted, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks the verifier why a manual payment is being rejected. Returns the trimmed
/// reason, or null when cancelled. The reason is required (at least 3 characters)
/// so the customer always gets an actionable explanation.
Future<String?> showRejectReasonDialog(
  BuildContext context, {
  String title = 'Reject payment',
  String hint = 'e.g. amount does not match, reference not found',
}) async {
  final controller = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final reason = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: KemekemColors.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      content: Form(
        key: formKey,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          minLines: 1,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Reason (required)',
            hintText: hint,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          validator: (v) {
            final text = (v ?? '').trim();
            if (text.length < 3) return 'Enter a reason (at least 3 characters)';
            return null;
          },
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
          child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
            minimumSize: const Size(96, 44),
          ),
          onPressed: () {
            if (formKey.currentState?.validate() != true) return;
            Navigator.pop(ctx, controller.text.trim());
          },
          child: const Text('Reject', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  controller.dispose();
  return reason;
}

/// Inline error line used inside dialogs/sheets under the form fields.
class AdminInlineError extends StatelessWidget {
  final String? message;

  const AdminInlineError(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: KemekemColors.error, size: 16),
          const SizedBox(width: 6),
          Expanded(
            child: Text(message!, style: TextStyle(color: KemekemColors.error, fontSize: 12, height: 1.3)),
          ),
        ],
      ),
    );
  }
}
