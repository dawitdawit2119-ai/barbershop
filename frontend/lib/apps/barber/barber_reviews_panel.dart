import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';

class BarberReviewsPanel extends StatefulWidget {
  final String barberId;

  const BarberReviewsPanel({super.key, required this.barberId});

  @override
  State<BarberReviewsPanel> createState() => _BarberReviewsPanelState();
}

class _BarberReviewsPanelState extends State<BarberReviewsPanel> {
  List<ReviewSummary> _reviews = [];
  bool _loading = true;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final reviews = await ApiService.getBarberReviews(widget.barberId);
    if (!mounted) return;
    setState(() {
      _reviews = reviews;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final avg = _reviews.isEmpty
        ? 0.0
        : _reviews.map((r) => r.overallRating).reduce((a, b) => a + b) / _reviews.length;

    return Card(
      color: KemekemColors.surfaceElevated,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: () => setState(() => _expanded = !_expanded),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('MY REVIEWS', style: kemekemLabel(color: KemekemColors.goldBright)),
                        const SizedBox(height: 4),
                        Text(
                          _loading
                              ? 'Loading…'
                              : _reviews.isEmpty
                                  ? 'No reviews yet'
                                  : '${avg.toStringAsFixed(1)} ★ · ${_reviews.length} reviews',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                  Icon(_expanded ? Icons.expand_less : Icons.expand_more, color: KemekemColors.goldBright),
                ],
              ),
              if (_expanded) ...[
                const SizedBox(height: 12),
                if (_loading)
                  const LinearProgressIndicator(color: KemekemColors.gold)
                else if (_reviews.isEmpty)
                  const SizedBox(
                    height: 100,
                    child: KEmptyState(
                      icon: Icons.star_outline,
                      title: 'No reviews yet',
                      description: 'Approved client reviews will show here.',
                    ),
                  )
                else
                  ..._reviews.take(8).map(
                        (r) => ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text('${r.customerName} · ${r.overallRating.toStringAsFixed(1)}★'),
                          subtitle: Text(
                            r.comment?.isNotEmpty == true ? r.comment! : 'No written comment',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
