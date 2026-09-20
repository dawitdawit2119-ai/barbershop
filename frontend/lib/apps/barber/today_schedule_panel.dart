import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/widgets/motion.dart';

class TodaySchedulePanel extends StatelessWidget {
  final List<AppointmentSummary> appointments;
  final String? currentAppointmentId;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<AppointmentSummary>? onSelect;

  const TodaySchedulePanel({
    super.key,
    required this.appointments,
    this.currentAppointmentId,
    required this.expanded,
    required this.onToggle,
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (appointments.isEmpty) return const SizedBox.shrink();

    final remaining = appointments.where((a) => a.status != 'COMPLETED').length;

    return Card(
      color: KemekemColors.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: expanded ? "Collapse today's schedule" : "Expand today's schedule",
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "TODAY'S SCHEDULE",
                            style: TextStyle(
                              color: KemekemColors.goldBright,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$remaining appointment${remaining == 1 ? '' : 's'} left',
                            style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Icon(expanded ? Icons.expand_less : Icons.expand_more, color: KemekemColors.goldBright),
                  ],
                ),
              ),
              if (expanded) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: Colors.white12),
                ...appointments.asMap().entries.map((entry) => KFadeSlideIn(
                      index: entry.key,
                      child: _ScheduleRow(
                        appointment: entry.value,
                        isCurrent: entry.value.id == currentAppointmentId,
                        onTap: onSelect != null ? () => onSelect!(entry.value) : null,
                      ),
                    )),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleRow extends StatelessWidget {
  final AppointmentSummary appointment;
  final bool isCurrent;
  final VoidCallback? onTap;

  const _ScheduleRow({required this.appointment, required this.isCurrent, this.onTap});

  @override
  Widget build(BuildContext context) {
    final done = appointment.status == 'COMPLETED';
    final badgeColor = done
        ? KemekemColors.success.withValues(alpha: 0.15)
        : isCurrent
            ? KemekemColors.goldBright
            : KemekemColors.goldBright.withValues(alpha: 0.12);
    final badgeTextColor = done
        ? KemekemColors.success
        : isCurrent
            ? Colors.black
            : KemekemColors.goldBright;

    return Semantics(
      button: onTap != null,
      label: '${appointment.customerName}, ${appointment.serviceName} at ${appointment.displayTime}',
      child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            child: Text(
              appointment.displayTime,
              style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appointment.customerName,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  '${appointment.serviceName} · ${formatEtb(appointment.servicePriceEtb)}',
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              done ? 'Done' : isCurrent ? 'Now' : appointment.status.replaceAll('_', ' '),
              style: TextStyle(color: badgeTextColor, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    ),
    ),
    );
  }
}
