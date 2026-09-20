/// Composable skeleton loaders that mirror common screen shapes, built from [KShimmer].
///
/// Use these instead of a bare `CircularProgressIndicator` whenever a screen's first load can
/// take more than ~300ms: a skeleton that echoes the real layout reads as "content is arriving"
/// rather than "something is broken", and avoids the jarring blank→content jump a spinner causes.
library;

import 'package:flutter/material.dart';
import 'k_premium.dart';
import 'k_widgets.dart';

/// A single list-row skeleton: optional leading circle (avatar/icon), two text lines, optional
/// trailing block. Matches the shape of most `ListTile`-based rows across the app.
class KSkeletonRow extends StatelessWidget {
  final bool leadingCircle;
  final bool trailing;
  final EdgeInsetsGeometry padding;

  const KSkeletonRow({
    super.key,
    this.leadingCircle = true,
    this.trailing = false,
    this.padding = const EdgeInsets.symmetric(vertical: 10),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          if (leadingCircle) ...[
            const KShimmer(width: 44, height: 44, radius: 22),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                KShimmer(width: 160, height: 14, radius: 6),
                SizedBox(height: 8),
                KShimmer(width: 100, height: 11, radius: 6),
              ],
            ),
          ),
          if (trailing) ...[
            const SizedBox(width: 12),
            const KShimmer(width: 56, height: 24, radius: 8),
          ],
        ],
      ),
    );
  }
}

/// A card-shaped skeleton (title line, subtitle line, body block) matching [KCard]'s padding.
class KSkeletonCard extends StatelessWidget {
  final double height;

  const KSkeletonCard({super.key, this.height = 96});

  @override
  Widget build(BuildContext context) {
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const KShimmer(width: 140, height: 16, radius: 6),
          const SizedBox(height: 10),
          KShimmer(width: double.infinity, height: height, radius: 12),
        ],
      ),
    );
  }
}

/// N repeated [KSkeletonRow]s, for lists (today's appointments, notifications, payments…).
class KSkeletonList extends StatelessWidget {
  final int count;
  final bool leadingCircle;
  final bool trailing;

  const KSkeletonList({super.key, this.count = 4, this.leadingCircle = true, this.trailing = false});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        count,
        (i) => KSkeletonRow(leadingCircle: leadingCircle, trailing: trailing),
      ),
    );
  }
}

/// A grid of card skeletons (branch/barber/service pickers).
class KSkeletonGrid extends StatelessWidget {
  final int count;
  final double itemHeight;
  final int crossAxisCount;

  const KSkeletonGrid({super.key, this.count = 4, this.itemHeight = 140, this.crossAxisCount = 2});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: crossAxisCount,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.4,
      children: List.generate(count, (i) => KShimmer(width: double.infinity, height: itemHeight, radius: 16)),
    );
  }
}

/// A single stat/number tile skeleton (dashboard KPI cards).
class KSkeletonStat extends StatelessWidget {
  const KSkeletonStat({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        KShimmer(width: 70, height: 11, radius: 6),
        SizedBox(height: 8),
        KShimmer(width: 90, height: 22, radius: 6),
      ],
    );
  }
}

/// Full-screen skeleton: a title bar, a couple of stat tiles, then a list. Good default for
/// "first load of an admin tab" — pass [rows] to size it to the expected content.
class KSkeletonScreen extends StatelessWidget {
  final int rows;
  final bool showStats;

  const KSkeletonScreen({super.key, this.rows = 5, this.showStats = true});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading content',
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          const KShimmer(width: 160, height: 22, radius: 8),
          const SizedBox(height: 16),
          if (showStats) ...[
            Row(
              children: const [
                Expanded(child: KSkeletonStat()),
                SizedBox(width: 20),
                Expanded(child: KSkeletonStat()),
                SizedBox(width: 20),
                Expanded(child: KSkeletonStat()),
              ],
            ),
            const SizedBox(height: 24),
          ],
          KSkeletonList(count: rows),
        ],
      ),
    );
  }
}
