import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/models/models.dart';
import '../../../core/theme/kemekem_theme.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/k_premium.dart';
import '../../../core/widgets/motion.dart';

/// One upcoming / in-progress appointment with the actions that make sense for its status.
///
/// Rendered on a light tile (black text) on the home screen and on the full bookings list.
class CustomerAppointmentRow extends StatelessWidget {
  final AppointmentSummary appointment;
  final VoidCallback? onCancel;
  final VoidCallback? onPayDeposit;
  final VoidCallback? onPaymentStatus;
  final VoidCallback? onSubmitReference;
  final VoidCallback? onBookAgain;

  const CustomerAppointmentRow({
    super.key,
    required this.appointment,
    this.onCancel,
    this.onPayDeposit,
    this.onPaymentStatus,
    this.onSubmitReference,
    this.onBookAgain,
  });

  @override
  Widget build(BuildContext context) {
    final appt = appointment;
    final locale = Localizations.localeOf(context).toString();
    final pendingPayment = appt.status == 'PENDING_PAYMENT';
    final inProgress = appt.status == 'ARRIVED' || appt.status == 'IN_SERVICE';
    final scheduledStr = appt.startTime != null
        ? DateFormat('EEE, MMM d • HH:mm', locale).format(appt.startTime!)
        : _statusLabel(appt.status);
    final scheduledTime = appt.startTime != null
        ? DateFormat('HH:mm', locale).format(appt.startTime!)
        : '';
    final estimatedStr = appt.estimatedStart != null
        ? DateFormat('HH:mm', locale).format(appt.estimatedStart!)
        : null;
    final isLate = appt.delayMinutes >= 10;
    final isEarly = appt.delayMinutes <= -10;

    final actionButtonStyle = TextButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 12));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(appt.serviceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.black)),
                ),
                const SizedBox(width: 8),
                KCrossFade(
                  value: '$pendingPayment:${appt.delayMinutes}',
                  child: pendingPayment
                      ? const KBadge(
                          label: 'Deposit due',
                          color: Colors.deepOrange,
                          compact: true)
                      : isLate
                          ? KBadge(
                              label: 'Late +${appt.delayMinutes}m',
                              color: Colors.orange,
                              compact: true)
                          : isEarly
                              ? KBadge(
                                  label: 'Early ${appt.delayMinutes}m',
                                  color: KemekemColors.success,
                                  compact: true)
                              : KBadge(
                                  label: 'On time',
                                  color: KemekemColors.success,
                                  compact: true),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${appt.barberName ?? "Barber"} • $scheduledStr',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
            if (estimatedStr != null && estimatedStr != scheduledTime)
              Text(
                'Est. start $estimatedStr${appt.statusDetail != null ? " • ${appt.statusDetail}" : ""}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isLate ? Colors.deepOrange : const Color(0xFF8A6D00),
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            Text(formatEtb(appt.servicePriceEtb),
                style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (pendingPayment) ...[
                  if (onPaymentStatus != null)
                    TextButton(
                      onPressed: onPaymentStatus,
                      style: actionButtonStyle,
                      child: const Text('Status',
                          style:
                              TextStyle(color: Colors.black87, fontSize: 12)),
                    ),
                  if (onPayDeposit != null)
                    TextButton(
                      onPressed: onPayDeposit,
                      style: actionButtonStyle,
                      child: const Text('Pay deposit',
                          style: TextStyle(
                              color: Color(0xFF8A6D00),
                              fontSize: 12,
                              fontWeight: FontWeight.w700)),
                    ),
                ],
                if (inProgress && onSubmitReference != null)
                  TextButton.icon(
                    onPressed: onSubmitReference,
                    style: actionButtonStyle,
                    icon: const Icon(Icons.receipt_long_rounded,
                        size: 16, color: Color(0xFF8A6D00)),
                    label: const Text('Submit payment reference',
                        style: TextStyle(
                            color: Color(0xFF8A6D00),
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ),
                if (onBookAgain != null)
                  TextButton.icon(
                    onPressed: onBookAgain,
                    style: actionButtonStyle,
                    icon: const Icon(Icons.replay_rounded,
                        size: 16, color: Colors.black87),
                    label: const Text('Book again',
                        style: TextStyle(
                            color: Colors.black87,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                  ),
                if (!inProgress && onCancel != null)
                  TextButton(
                    onPressed: onCancel,
                    style: actionButtonStyle,
                    child: Text('Cancel booking',
                        style: TextStyle(
                            color: KemekemColors.error, fontSize: 12)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'PENDING_PAYMENT':
        return 'Awaiting deposit';
      case 'ARRIVED':
        return 'Checked in';
      case 'IN_SERVICE':
        return 'In the chair';
      default:
        return 'Scheduled';
    }
  }
}
