import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/kemekem_theme.dart';
import '../../../core/widgets/a11y.dart';
import '../../../core/widgets/motion.dart';

/// Prominent "It's your turn" alert. Vibrates once and blocks until dismissed so the customer
/// cannot miss the call even if the phone was in their pocket.
Future<void> showYourTurnDialog(BuildContext context,
    {int? queueNumber, String? branchName}) async {
  HapticFeedback.vibrate();
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      backgroundColor: KemekemColors.surfaceElevated,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(KemekemRadii.lg)),
      child: KLiveAnnouncement(
        announcement: branchName != null && branchName.isNotEmpty
            ? "It's your turn — head to the chair at $branchName"
            : "It's your turn — head to the chair",
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              KFadeSlideIn(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: KemekemColors.goldBright,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: KemekemColors.gold.withValues(alpha: 0.45),
                          blurRadius: 28)
                    ],
                  ),
                  child: const Icon(Icons.chair_alt_rounded,
                      color: Colors.black, size: 36),
                ),
              ),
              const SizedBox(height: 20),
              Text("It's your turn",
                  textAlign: TextAlign.center,
                  style: kemekemDisplay(context, size: 26)),
              const SizedBox(height: 8),
              Text(
                branchName != null && branchName.isNotEmpty
                    ? 'Head to the chair at $branchName — your barber is ready for you.'
                    : 'Head to the chair — your barber is ready for you.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: KemekemColors.textSecondary,
                    height: 1.4,
                    fontSize: 14),
              ),
              if (queueNumber != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: KemekemColors.goldBright.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(KemekemRadii.pill),
                    border: Border.all(
                        color: KemekemColors.goldBright.withValues(alpha: 0.5)),
                  ),
                  child: Text(
                    'Queue #$queueNumber',
                    style: TextStyle(
                        color: KemekemColors.goldBright,
                        fontWeight: FontWeight.w800,
                        fontSize: 13),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: KemekemColors.goldBright,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                  ),
                  child: const Text("I'm on my way",
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
