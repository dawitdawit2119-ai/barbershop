import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/kemekem_theme.dart';
import '../../../core/utils/money.dart';
import '../branch_reviews_screen.dart';

class BranchDetailSheet extends StatelessWidget {
  final DiscoveryBranch branch;
  final bool isSelected;
  final VoidCallback onSelect;
  final VoidCallback onBook;

  const BranchDetailSheet({
    super.key,
    required this.branch,
    required this.isSelected,
    required this.onSelect,
    required this.onBook,
  });

  Future<void> _openDirections() async {
    if (branch.latitude == null || branch.longitude == null) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${branch.latitude},${branch.longitude}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final distanceLabel = branch.distanceKm > 0
        ? '${branch.distanceKm.toStringAsFixed(1)} km away'
        : branch.locationCity;

    return Semantics(
      label:
          '${branch.name}, ${branch.area}${isSelected ? ', your branch' : ''}',
      container: true,
      child: Container(
        decoration: BoxDecoration(
          color: KemekemColors.surfaceElevated,
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl)),
          boxShadow: const [
            BoxShadow(
                color: Colors.black54, blurRadius: 24, offset: Offset(0, -8))
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: KemekemColors.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: KemekemGradients.shop(
                            branch.name.hashCode.abs() % 6),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(Icons.storefront_rounded,
                          color: Colors.white70, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(branch.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: kemekemDisplay(context, size: 22)),
                          const SizedBox(height: 4),
                          Text('${branch.area} · $distanceLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: KemekemColors.textSecondary,
                                  fontSize: 13)),
                        ],
                      ),
                    ),
                    if (branch.averageRating > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: KemekemColors.surfaceElevated,
                          borderRadius:
                              BorderRadius.circular(KemekemRadii.pill),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.star_rounded,
                                color: KemekemColors.goldBright, size: 16),
                            const SizedBox(width: 4),
                            Text(branch.averageRating.toStringAsFixed(1),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _InfoChip(
                        icon: Icons.content_cut_rounded,
                        label: '${branch.barberCount} barbers'),
                    _InfoChip(
                        icon: Icons.chair_alt_rounded,
                        label: '${branch.chairsCount} chairs'),
                    if (branch.minPriceEtb > 0)
                      _InfoChip(
                          icon: Icons.payments_rounded,
                          label: 'From ${formatEtb(branch.minPriceEtb)}'),
                    _InfoChip(
                        icon: Icons.location_city_rounded,
                        label: branch.locationCity),
                  ],
                ),
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BranchReviewsScreen(
                          branchId: branch.id, branchName: branch.name),
                    ),
                  ),
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: const Text('Read reviews'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: KemekemColors.textPrimary,
                    side: BorderSide(color: KemekemColors.border),
                    minimumSize: const Size.fromHeight(44),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            branch.latitude != null ? _openDirections : null,
                        icon: const Icon(Icons.directions_rounded, size: 18),
                        label: const Text('Directions'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: KemekemColors.textPrimary,
                          side: BorderSide(color: KemekemColors.border),
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: onBook,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: KemekemColors.goldBright,
                          foregroundColor: Colors.black,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        child: Text(isSelected ? 'Book here' : 'Select & book',
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                if (!isSelected) ...[
                  const SizedBox(height: 10),
                  TextButton(
                      onPressed: onSelect,
                      child: const Text('Set as my branch')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: KemekemColors.surfaceElevated,
        borderRadius: BorderRadius.circular(KemekemRadii.pill),
        border: Border.all(color: KemekemColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: KemekemColors.goldBright),
          const SizedBox(width: 6),
          Text(label,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
