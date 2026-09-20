import 'package:flutter/material.dart';
import '../../core/models/models.dart';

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
      color: const Color(0xFF1A1A1D),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "TODAY'S SCHEDULE",
                        style: TextStyle(
                          color: Colors.amber.shade400,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$remaining appointment${remaining == 1 ? '' : 's'} left',
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more, color: Colors.amber),
                ],
              ),
              if (expanded) ...[
                const SizedBox(height: 12),
                const Divider(height: 1, color: Colors.white12),
                ...appointments.map((a) => _ScheduleRow(
                      appointment: a,
                      isCurrent: a.id == currentAppointmentId,
                      onTap: onSelect != null ? () => onSelect!(a) : null,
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
        ? Colors.greenAccent.withValues(alpha: 0.15)
        : isCurrent
            ? Colors.amber
            : Colors.amber.withValues(alpha: 0.12);
    final badgeTextColor = done
        ? Colors.greenAccent
        : isCurrent
            ? Colors.black
            : Colors.amber;

    return InkWell(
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
              style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w600, fontSize: 13),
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
                ),
                Text(
                  '${appointment.serviceName} · ${appointment.servicePriceEtb.toStringAsFixed(0)} ETB',
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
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
    );
  }
}
