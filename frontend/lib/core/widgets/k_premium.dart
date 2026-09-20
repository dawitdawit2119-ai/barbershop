import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/kemekem_theme.dart';
import '../utils/money.dart';
import 'a11y.dart';


/// Ambient hero background with soft gold orbs — Uber/modern app feel.
class KHeroBackground extends StatelessWidget {
  final Widget child;
  final double height;

  const KHeroBackground({super.key, required this.child, this.height = 280});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: -40,
          right: -30,
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [KemekemColors.gold.withValues(alpha: 0.18), Colors.transparent]),
            ),
          ),
        ),
        Positioned(
          top: 60,
          left: -50,
          child: Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [KemekemColors.gold.withValues(alpha: 0.08), Colors.transparent]),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class KQuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  const KQuickAction({super.key, required this.icon, required this.label, required this.onTap, this.highlight = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: highlight ? KemekemColors.goldBright : KemekemColors.surfaceElevated,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: highlight ? KemekemColors.goldBright : KemekemColors.border),
              boxShadow: highlight ? [BoxShadow(color: KemekemColors.gold.withValues(alpha: 0.25), blurRadius: 16)] : null,
            ),
            child: Icon(icon, color: highlight ? Colors.black : KemekemColors.textPrimary, size: 24),
          ),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: KemekemColors.textSecondary)),
        ],
      ),
    );
  }
}

class KRebookCard extends StatelessWidget {
  final String barberName;
  final String serviceName;
  final double? rating;
  final VoidCallback onBook;

  const KRebookCard({
    super.key,
    required this.barberName,
    required this.serviceName,
    this.rating,
    required this.onBook,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: KemekemGradients.avatar(barberName),
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        border: Border.all(color: KemekemColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: KemekemColors.gold, width: 2),
              gradient: KemekemGradients.goldShimmer,
            ),
            child: Center(child: Text(barberName[0], style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.black, fontSize: 20))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(barberName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(width: 8),
                    const KBadge(label: 'PRO', compact: true),
                  ],
                ),
                Text(serviceName, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
                if (rating != null && rating! > 0)
                  Row(
                    children: [
                      Icon(Icons.star_rounded, color: KemekemColors.gold, size: 14),
                      Text(' ${rating!.toStringAsFixed(1)}', style: TextStyle(fontSize: 12, color: KemekemColors.gold)),
                    ],
                  ),
              ],
            ),
          ),
          TextButton(
            onPressed: onBook,
            style: TextButton.styleFrom(
              backgroundColor: KemekemColors.textPrimary,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
            ),
            child: const Text('Book', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class KBadge extends StatelessWidget {
  final String label;
  final Color? color;
  final bool compact;

  const KBadge({super.key, required this.label, this.color, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: compact ? 2 : 4),
      decoration: BoxDecoration(
        color: (color ?? KemekemColors.gold).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(KemekemRadii.pill),
        border: Border.all(color: (color ?? KemekemColors.gold).withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color ?? KemekemColors.gold,
          fontSize: compact ? 9 : 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

class PremiumShopCard extends StatelessWidget {
  final int index;
  final String name;
  final String area;
  final String distance;
  final int barberCount;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onBook;
  final VoidCallback? onReviews;

  const PremiumShopCard({
    super.key,
    required this.index,
    required this.name,
    required this.area,
    required this.distance,
    required this.barberCount,
    this.selected = false,
    required this.onTap,
    this.onBook,
    this.onReviews,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 272,
        transform: Matrix4.diagonal3Values(selected ? 1.0 : 0.98, selected ? 1.0 : 0.98, 1.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(KemekemRadii.xl),
          border: Border.all(color: selected ? KemekemColors.goldBright : KemekemColors.border, width: selected ? 1.5 : 1),
          boxShadow: selected ? [BoxShadow(color: KemekemColors.gold.withValues(alpha: 0.15), blurRadius: 24)] : kemekemElevation(0.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                Container(
                  height: 156,
                  decoration: BoxDecoration(gradient: KemekemGradients.shop(index)),
                  child: Stack(
                    children: [
                      Positioned(
                        bottom: -20,
                        right: -20,
                        child: Icon(Icons.chair_alt_rounded, size: 100, color: Colors.white.withValues(alpha: 0.04)),
                      ),
                      Center(
                        child: Icon(Icons.storefront_rounded, size: 56, color: KemekemColors.gold.withValues(alpha: 0.35)),
                      ),
                    ],
                  ),
                ),
                Positioned(top: 14, left: 14, child: KBadge(label: 'OPEN · 9–22', color: KemekemColors.success)),
                if (onReviews != null)
                  Positioned(
                    top: 14,
                    right: 14,
                    child: GestureDetector(
                      onTap: onReviews,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                        child: Row(
                          children: [
                            Icon(Icons.star_rounded, color: KemekemColors.goldBright, size: 14),
                            const SizedBox(width: 4),
                            const Text('Reviews', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 14,
                  right: 14,
                  child: GestureDetector(
                    onTap: onBook,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: KemekemColors.textPrimary, shape: BoxShape.circle),
                      child: const Icon(Icons.favorite_border_rounded, color: Colors.black, size: 18),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, letterSpacing: -0.3)),
                  const SizedBox(height: 4),
                  Text('$area · $barberCount barbers', style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.near_me_rounded, size: 14, color: KemekemColors.textMuted),
                          const SizedBox(width: 4),
                          Text(distance, style: TextStyle(color: KemekemColors.textMuted, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      if (onBook != null)
                        KTapTarget(
                          onTap: onBook,
                          label: 'Book at $name',
                          child: Text('Book now →', style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w700, fontSize: 14)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class KMapLocationPicker extends StatelessWidget {
  final String title;
  final List<MapLocationItem> items;
  final String? selectedId;
  final ValueChanged<MapLocationItem> onSelect;
  final bool fullBleed;

  const KMapLocationPicker({
    super.key,
    required this.title,
    required this.items,
    this.selectedId,
    required this.onSelect,
    this.fullBleed = false,
  });

  @override
  Widget build(BuildContext context) {
    final mapHeight = fullBleed ? MediaQuery.of(context).size.height * 0.72 : 340.0;
    Widget mapBody = Container(
      height: fullBleed ? double.infinity : mapHeight,
      width: double.infinity,
      margin: fullBleed ? EdgeInsets.zero : const EdgeInsets.fromLTRB(20, 0, 20, 0),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: fullBleed ? BorderRadius.zero : BorderRadius.circular(KemekemRadii.xl),
        border: fullBleed ? null : Border.all(color: KemekemColors.border),
      ),
      child: ClipRRect(
        borderRadius: fullBleed ? BorderRadius.zero : BorderRadius.circular(KemekemRadii.xl),
        child: CustomPaint(
          painter: _MapGridPainter(),
          child: Stack(
            children: [
              for (var i = 0; i < items.length; i++)
                Positioned(
                  left: 40.0 + (i * 70) % 200,
                  top: 60.0 + (i * 50) % 160,
                  child: _MapPin(selected: items[i].id == selectedId, onTap: () => onSelect(items[i])),
                ),
              Positioned(
                bottom: 24,
                left: 0,
                right: 0,
                child: Center(child: Icon(Icons.my_location_rounded, color: KemekemColors.goldBright, size: 28)),
              ),
            ],
          ),
        ),
      ),
    );

    return Stack(
      fit: fullBleed ? StackFit.expand : StackFit.loose,
      children: [
        if (fullBleed) Positioned.fill(child: mapBody) else mapBody,
        if (!fullBleed)
          Positioned(
            left: 32,
            right: 32,
            bottom: 0,
            child: _LocationSheet(
              title: title,
              item: items.firstWhere((e) => e.id == selectedId, orElse: () => items.first),
              onBook: () => onSelect(items.firstWhere((e) => e.id == selectedId, orElse: () => items.first)),
            ),
          ),
      ],
    );
  }
}

class MapLocationItem {
  final String id;
  final String name;
  final String subtitle;
  final String distance;
  final double rating;

  const MapLocationItem({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.distance,
    this.rating = 4.9,
  });
}

class _MapPin extends StatelessWidget {
  final bool selected;
  final VoidCallback onTap;

  const _MapPin({required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(
        Icons.location_on_rounded,
        color: selected ? KemekemColors.goldBright : KemekemColors.textPrimary,
        size: selected ? 36 : 28,
      ),
    );
  }
}

class _LocationSheet extends StatelessWidget {
  final String title;
  final MapLocationItem item;
  final VoidCallback onBook;

  const _LocationSheet({required this.title, required this.item, required this.onBook});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: KemekemColors.cardLight,
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        boxShadow: kemekemElevation(0.4),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: KemekemGradients.shop(0),
            ),
            child: Icon(Icons.storefront_rounded, color: KemekemColors.gold),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Colors.black)),
                Text('${item.distance} · ★ ${item.rating}', style: const TextStyle(color: Colors.black54, fontSize: 12)),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: onBook,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: const Text('Book Now', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    const step = 32.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    final road = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(size.width * 0.2, size.height * 0.3), Offset(size.width * 0.85, size.height * 0.7), road);
    canvas.drawLine(Offset(size.width * 0.1, size.height * 0.75), Offset(size.width * 0.7, size.height * 0.35), road);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class BarberSelectCard extends StatelessWidget {
  final String name;
  final double rating;
  final int reviews;
  final bool isPro;
  final bool selected;
  final bool fastest;
  final VoidCallback onTap;

  const BarberSelectCard({
    super.key,
    required this.name,
    required this.rating,
    required this.reviews,
    this.isPro = true,
    this.selected = false,
    this.fastest = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? KemekemColors.surfaceHover : KemekemColors.surfaceElevated,
          borderRadius: BorderRadius.circular(KemekemRadii.lg),
          border: Border.all(color: selected ? KemekemColors.goldBright : KemekemColors.border, width: selected ? 1.5 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: KemekemGradients.avatar(name),
                border: Border.all(color: KemekemColors.gold.withValues(alpha: 0.4)),
              ),
              child: Center(child: Text(name[0], style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: KemekemColors.goldBright))),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                      if (isPro) ...[const SizedBox(width: 8), const KBadge(label: 'PRO BARBER', compact: true)],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.star_rounded, color: KemekemColors.gold, size: 16),
                      Text(' $rating · $reviews reviews', style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
                    ],
                  ),
                  if (fastest)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: KBadge(label: 'FASTEST SLOT', color: KemekemColors.success),
                    ),
                ],
              ),
            ),
            Icon(selected ? Icons.check_circle_rounded : Icons.chevron_right_rounded, color: selected ? KemekemColors.goldBright : KemekemColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class ServiceSelectTile extends StatelessWidget {
  final String name;
  final String description;
  final int minutes;
  final double priceEtb;
  final VoidCallback onTap;

  const ServiceSelectTile({
    super.key,
    required this.name,
    required this.description,
    required this.minutes,
    required this.priceEtb,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$name, $minutes minutes, ${formatEtb(priceEtb)}',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        child: InkWell(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      borderRadius: BorderRadius.circular(KemekemRadii.lg),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: KemekemColors.surfaceElevated,
          borderRadius: BorderRadius.circular(KemekemRadii.lg),
          border: Border.all(color: KemekemColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, letterSpacing: -0.3)),
                  const SizedBox(height: 6),
                  Text(description, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13, height: 1.35)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded, size: 14, color: KemekemColors.textMuted),
                      Text(' $minutes min', style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(formatEtb(priceEtb, withSuffix: false), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22, color: KemekemColors.goldBright)),
                Text('ETB', style: TextStyle(color: KemekemColors.textMuted, fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ],
        ),
      ),
        ),
      ),
    );
  }
}


class KStickyBookingFooter extends StatelessWidget {
  final String summary;
  final String price;
  final String buttonLabel;
  final VoidCallback onConfirm;
  final bool loading;
  /// When false, the button is disabled (e.g. no time slot chosen yet) and [disabledHint],
  /// if given, replaces the summary line so the user knows what's missing.
  final bool enabled;
  final String? disabledHint;

  const KStickyBookingFooter({
    super.key,
    required this.summary,
    required this.price,
    required this.buttonLabel,
    required this.onConfirm,
    this.loading = false,
    this.enabled = true,
    this.disabledHint,
  });

  @override
  Widget build(BuildContext context) {
    final canConfirm = enabled && !loading;
    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: KemekemColors.cardLight,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 20, offset: const Offset(0, -4))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  !enabled && disabledHint != null ? disabledHint! : summary,
                  style: TextStyle(color: !enabled ? KemekemColors.gold : Colors.black54, fontSize: 12),
                ),
                Text(price, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 20)),
              ],
            ),
          ),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: canConfirm ? onConfirm : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.black26,
                padding: const EdgeInsets.symmetric(horizontal: 28),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
              ),
              child: loading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(buttonLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}

class KTabPills extends StatelessWidget {
  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onChanged;

  const KTabPills({super.key, required this.tabs, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: KemekemColors.surfaceElevated, borderRadius: BorderRadius.circular(KemekemRadii.pill)),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final active = i == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: active ? KemekemColors.textPrimary : Colors.transparent,
                  borderRadius: BorderRadius.circular(KemekemRadii.pill),
                ),
                child: Text(
                  tabs[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: active ? Colors.black : KemekemColors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class KShimmer extends StatefulWidget {
  final double width;
  final double height;
  final double radius;

  const KShimmer({super.key, required this.width, required this.height, this.radius = 12});

  @override
  State<KShimmer> createState() => _KShimmerState();
}

class _KShimmerState extends State<KShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1 + _c.value * 2, 0),
              end: Alignment(-0.5 + _c.value * 2, 0),
              colors: const [Color(0xFF1A1A1A), Color(0xFF2A2A2A), Color(0xFF1A1A1A)],
            ),
          ),
        );
      },
    );
  }
}
