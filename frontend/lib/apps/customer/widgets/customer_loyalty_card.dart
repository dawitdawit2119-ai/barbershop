import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/kemekem_theme.dart';
import '../../../core/widgets/k_layouts.dart';

class CustomerLoyaltyCard extends StatelessWidget {
  final LoyaltySummary loyalty;

  const CustomerLoyaltyCard({super.key, required this.loyalty});

  @override
  Widget build(BuildContext context) {
    return KBentoTile(
      gradient: const LinearGradient(colors: [Color(0xFF1E1E1E), Color(0xFF121212)]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(loyalty.vipTier.toUpperCase(), style: kemekemLabel(color: KemekemColors.goldBright)),
              const Icon(Icons.stars_rounded, color: KemekemColors.goldBright, size: 20),
            ],
          ),
          const SizedBox(height: 12),
          Text('${loyalty.pointsBalance}', style: kemekemDisplay(context, size: 36, color: Colors.white)),
          const Text('Reward Points Available', style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
        ],
      ),
    );
  }
}
