import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/kemekem_theme.dart';
import '../../../core/widgets/k_layouts.dart';
import '../../../core/widgets/k_widgets.dart';

class CustomerWaitlistCard extends StatelessWidget {
  final WaitlistOffer offer;
  final ValueChanged<WaitlistOffer> onAccept;
  final ValueChanged<WaitlistOffer> onDecline;

  const CustomerWaitlistCard({
    super.key,
    required this.offer,
    required this.onAccept,
    required this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: KBentoTile(
        gradient: const LinearGradient(colors: [Color(0xFF0F2027), Color(0xFF203A43)]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.flash_on_rounded, color: Colors.amber, size: 20),
                const SizedBox(width: 8),
                Text('EARLIER SLOT OFFERED', style: kemekemLabel(color: Colors.amber)),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'A slot opened with ${offer.barberName} for ${offer.serviceName}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              DateFormat('EEEE, MMM d · HH:mm').format(offer.offeredStartTime),
              style: const TextStyle(color: KemekemColors.textMuted, fontSize: 13),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: KPrimaryButton(
                    label: 'Accept Slot',
                    onPressed: () => onAccept(offer),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: () => onDecline(offer),
                  child: const Text('Decline'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
