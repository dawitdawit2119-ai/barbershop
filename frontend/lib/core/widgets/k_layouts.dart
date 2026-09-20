import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/kemekem_theme.dart';
import '../utils/money.dart';


/// Diagonal brand panel — login / onboarding hero.
class KDiagonalBrandPanel extends StatelessWidget {
  final Widget child;
  final double heightFactor;

  const KDiagonalBrandPanel({super.key, required this.child, this.heightFactor = 0.38});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * heightFactor;
    return ClipPath(
      clipper: _DiagonalClipper(),
      child: Container(
        height: h,
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF2A1F0A), Color(0xFF0A0A0A), Color(0xFF000000)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -30,
              right: -20,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [KemekemColors.gold.withValues(alpha: 0.22), Colors.transparent]),
                ),
              ),
            ),
            Positioned(
              bottom: 40,
              left: -40,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: KemekemColors.gold.withValues(alpha: 0.12), width: 24),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _DiagonalClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height - 48)
      ..quadraticBezierTo(size.width * 0.5, size.height + 12, size.width, size.height - 64)
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Bento tile — asymmetric dashboard cells.
class KBentoTile extends StatelessWidget {
  final Widget child;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final bool light;

  const KBentoTile({
    super.key,
    required this.child,
    this.color,
    this.gradient,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.light = false,
  });

  @override
  Widget build(BuildContext context) {
    final tile = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? (light ? KemekemColors.cardLight : KemekemColors.surfaceElevated)) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        border: Border.all(color: light ? Colors.transparent : KemekemColors.border.withValues(alpha: 0.7)),
      ),
      child: child,
    );

    if (onTap == null) return tile;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap?.call();
        },
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        child: tile,
      ),
    );
  }
}


/// Boarding-pass style booking ticket.
class KBoardingPass extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<(String, String)> rows;
  final String total;
  final Widget? header;

  const KBoardingPass({
    super.key,
    required this.title,
    required this.subtitle,
    required this.rows,
    required this.total,
    this.header,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(KemekemRadii.xl),
        boxShadow: [BoxShadow(color: KemekemColors.gold.withValues(alpha: 0.12), blurRadius: 32, offset: const Offset(0, 12))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1A1408), Color(0xFF0D0D0D)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: KemekemColors.goldBright),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text('KEMEKEM', style: kemekemLabel(color: KemekemColors.goldBright, spacing: 2)),
                    ),
                    const Spacer(),
                    Icon(Icons.confirmation_number_outlined, color: KemekemColors.goldBright, size: 22),
                  ],
                ),
                const SizedBox(height: 20),
                if (header != null) ...[header!, const SizedBox(height: 16)],
                Text(title, style: kemekemDisplay(context, size: 26)),
                const SizedBox(height: 4),
                Text(subtitle, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 14)),
              ],
            ),
          ),
          _PerforationLine(),
          Container(
            width: double.infinity,
            color: KemekemColors.cardLight,
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            child: Column(
              children: [
                ...rows.map((row) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 72,
                            child: Text(row.$1.toUpperCase(), style: kemekemLabel(color: Colors.black38, spacing: 0.8)),
                          ),
                          Expanded(
                            child: Text(row.$2, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700, fontSize: 15)),
                          ),
                        ],
                      ),
                    )),
                const Divider(height: 24, color: Color(0xFFE0E0E0)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('TOTAL', style: kemekemLabel(color: Colors.black45, spacing: 1)),
                    Text('$total ETB', style: kemekemDisplay(context, size: 28, color: Colors.black)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PerforationLine extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 20,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(height: 1, color: KemekemColors.border),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(
              12,
              (_) => Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: KemekemColors.bg, shape: BoxShape.circle),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vertical week strip for date selection (booking step 3).
class KVerticalWeekStrip extends StatelessWidget {
  final DateTime selected;
  final int days;
  final ValueChanged<DateTime> onSelect;

  const KVerticalWeekStrip({
    super.key,
    required this.selected,
    this.days = 7,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: KemekemColors.surfaceElevated,
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        border: Border.all(color: KemekemColors.border),
      ),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: days,
        separatorBuilder: (_, __) => const SizedBox(height: 6),
        itemBuilder: (_, i) {
          final date = DateTime.now().add(Duration(days: i));
          final isSelected = _sameDay(date, selected);
          return GestureDetector(
            onTap: () => onSelect(date),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 8),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? KemekemColors.cardLight : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Text(
                    _weekday(date),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? Colors.black54 : KemekemColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${date.day}',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? Colors.black : KemekemColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  String _weekday(DateTime d) {
    const names = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return names[d.weekday - 1];
  }
}

/// 3-column time slot grid.
class KTimeSlotGrid extends StatelessWidget {
  final List<DateTime> slots;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;

  const KTimeSlotGrid({super.key, required this.slots, this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.2,
      ),
      itemCount: slots.length,
      itemBuilder: (_, i) {
        final slot = slots[i];
        final isSelected = selected != null && slot.isAtSameMomentAs(selected!);
        return GestureDetector(
          onTap: () => onSelect(slot),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? KemekemColors.cardLight : KemekemColors.surfaceElevated,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: isSelected ? KemekemColors.cardLight : KemekemColors.border),
            ),
            child: Text(
              _formatTime(slot),
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: isSelected ? Colors.black : KemekemColors.textPrimary,
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatTime(DateTime d) {
    final h = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

/// Square barber grid card.
class KBarberGridCard extends StatelessWidget {
  final String name;
  /// Null when there's no real rating to show yet (e.g. the "Any available" card) — the
  /// caption is shown instead rather than fabricating a number.
  final double? rating;
  final int reviews;
  /// Overrides the rating line with arbitrary text, e.g. "Fastest available".
  final String? caption;
  final bool selected;
  final bool fastest;
  final VoidCallback onTap;

  const KBarberGridCard({
    super.key,
    required this.name,
    this.rating,
    this.reviews = 0,
    this.caption,
    this.selected = false,
    this.fastest = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final subtitle = caption ?? (rating != null ? '★ ${rating!.toStringAsFixed(1)}' : null);
    return Semantics(
      button: true,
      selected: selected,
      label: subtitle != null ? '$name, $subtitle' : name,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(KemekemRadii.lg),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            decoration: BoxDecoration(
              gradient: selected ? KemekemGradients.goldShimmer : KemekemGradients.avatar(name),
              borderRadius: BorderRadius.circular(KemekemRadii.lg),
              border:
                  Border.all(color: selected ? KemekemColors.goldBright : KemekemColors.border, width: selected ? 2 : 1),
              boxShadow: selected ? [BoxShadow(color: KemekemColors.gold.withValues(alpha: 0.25), blurRadius: 16)] : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (fastest)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration:
                        BoxDecoration(color: KemekemColors.goldBright, borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                    child: const Text('FASTEST', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w900, color: Colors.black)),
                  ),
                CircleAvatar(
                  radius: 32,
                  backgroundColor: selected ? Colors.black.withValues(alpha: 0.15) : Colors.black26,
                  child: Text(name[0].toUpperCase(),
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: selected ? Colors.black : Colors.white)),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: selected ? Colors.black : Colors.white),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: selected ? Colors.black54 : KemekemColors.goldBright),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Menu-style service row — alternating layout.
class KServiceMenuRow extends StatelessWidget {
  final int index;
  final String name;
  final String description;
  final int minutes;
  final double priceEtb;
  final VoidCallback onTap;

  const KServiceMenuRow({
    super.key,
    required this.index,
    required this.name,
    required this.description,
    required this.minutes,
    required this.priceEtb,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reversed = index.isOdd;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: reversed ? KemekemColors.surfaceElevated : KemekemColors.bg,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(reversed ? 4 : KemekemRadii.lg),
            topRight: Radius.circular(reversed ? KemekemRadii.lg : 4),
            bottomLeft: Radius.circular(reversed ? KemekemRadii.lg : 4),
            bottomRight: Radius.circular(reversed ? 4 : KemekemRadii.lg),
          ),
          border: Border.all(color: KemekemColors.border),
        ),
        child: Row(
          children: [
            if (!reversed) ...[
              _priceTag(),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: kemekemDisplay(context, size: 18)),
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(description, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  const SizedBox(height: 8),
                  Text('$minutes min', style: kemekemLabel(color: KemekemColors.textMuted)),
                ],
              ),
            ),
            if (reversed) ...[
              const SizedBox(width: 16),
              _priceTag(),
            ],
            const SizedBox(width: 8),
            Icon(Icons.arrow_forward_rounded, color: KemekemColors.gold.withValues(alpha: 0.7), size: 20),
          ],
        ),
      ),
    );
  }

  Widget _priceTag() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: KemekemColors.goldBright.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: KemekemColors.gold.withValues(alpha: 0.3)),
      ),
      child: Text(
        formatEtb(priceEtb, withSuffix: false),
        style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.w800, fontSize: 16),
      ),
    );
  }
}

/// Role picker cards for registration.
class KRoleSelectCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const KRoleSelectCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: selected ? KemekemGradients.goldShimmer : null,
          color: selected ? null : KemekemColors.surfaceElevated,
          borderRadius: BorderRadius.circular(KemekemRadii.lg),
          border: Border.all(color: selected ? KemekemColors.goldBright : KemekemColors.border, width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: selected ? Colors.black.withValues(alpha: 0.12) : KemekemColors.bg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: selected ? Colors.black : KemekemColors.goldBright, size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: selected ? Colors.black : Colors.white)),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: selected ? Colors.black54 : KemekemColors.textSecondary)),
                ],
              ),
            ),
            Icon(Icons.check_circle_rounded, color: selected ? Colors.black : KemekemColors.border, size: 24),
          ],
        ),
      ),
    );
  }
}

/// Immersive full-bleed map shell for booking step 0.
class KImmersiveMapShell extends StatelessWidget {
  final Widget map;
  final Widget? bottomList;

  const KImmersiveMapShell({super.key, required this.map, this.bottomList});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        map,
        if (bottomList != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.35),
              decoration: BoxDecoration(
                color: KemekemColors.bg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 24, offset: const Offset(0, -8))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 8),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: KemekemColors.border, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  Expanded(child: bottomList!),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
