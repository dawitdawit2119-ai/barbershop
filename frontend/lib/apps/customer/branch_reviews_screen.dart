import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api/customer_api.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';

class BranchReviewsScreen extends StatefulWidget {
  final String branchId;
  final String branchName;

  const BranchReviewsScreen({super.key, required this.branchId, required this.branchName});

  @override
  State<BranchReviewsScreen> createState() => _BranchReviewsScreenState();
}

class _BranchReviewsScreenState extends State<BranchReviewsScreen> {
  List<ReviewSummary> _reviews = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final reviews = await CustomerApi.getBranchReviews(widget.branchId);
    if (!mounted) return;
    setState(() {
      _reviews = reviews;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Reviews · ${widget.branchName}'),
      ),
      body: _loading
          ? const KSkeletonScreen(showStats: false, rows: 4)
          : _reviews.isEmpty
              ? const KEmptyState(
                  icon: Icons.star_outline_rounded,
                  title: 'No reviews yet',
                  description: 'Verified customer feedback for this branch will appear here.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: _reviews.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final r = _reviews[i];
                    return KFadeSlideIn(
                      index: i,
                      child: KBentoTile(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(r.barberName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white)),
                                ),
                                const SizedBox(width: 8),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.star_rounded, size: 16, color: KemekemColors.goldBright),
                                    const SizedBox(width: 4),
                                    Text(
                                      r.overallRating.toStringAsFixed(1),
                                      style: TextStyle(
                                          color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (r.comment != null && r.comment!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(r.comment!, style: TextStyle(color: KemekemColors.textSecondary, fontSize: 13)),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
