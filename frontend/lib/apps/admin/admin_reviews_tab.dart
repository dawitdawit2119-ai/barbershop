import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';

class AdminReviewsTab extends StatefulWidget {
  const AdminReviewsTab({super.key});

  @override
  State<AdminReviewsTab> createState() => _AdminReviewsTabState();
}

class _AdminReviewsTabState extends State<AdminReviewsTab> {
  List<ReviewSummary> _reviews = [];
  List<AdminBarberDto> _barbers = [];
  bool _loading = true;
  String? _barberId;
  bool _pendingOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBarbers());
  }

  Future<void> _loadBarbers() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final barbers = await ApiService.listAdminBarbers(branchId);
    if (!mounted) return;

    setState(() {
      _barbers = barbers;
      _barberId = barbers.isNotEmpty ? barbers.first.id : null;
    });

    if (_barberId != null) {
      await _load();
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _load() async {
    if (_barberId == null) return;

    setState(() => _loading = true);
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final reviews = _pendingOnly
        ? await ApiService.getPendingBranchReviews(branchId)
        : await ApiService.getBarberReviews(_barberId!);
    if (!mounted) return;
    setState(() {
      _reviews = _pendingOnly
          ? reviews.where((r) => r.barberId == _barberId).toList()
          : reviews;
      _loading = false;
    });
  }

  Future<void> _moderate(ReviewSummary review, String status) async {
    final updated = await ApiService.moderateReview(review.id, status);
    if (!mounted) return;
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Moderation failed')));
      return;
    }
    _load();
  }

  bool get _canModerate {
    final session = context.read<AuthState>().session;
    return session?.access.canModerateReviews == true;
  }

  bool get _canRespond {
    final session = context.read<AuthState>().session;
    return session?.access.canRespondReviews == true;
  }

  Future<void> _respond(ReviewSummary review) async {
    final controller = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E1E),
        title: Text('Respond to ${review.customerName}', style: const TextStyle(color: Colors.amber)),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Owner response...', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );

    if (submitted != true || controller.text.trim().isEmpty) {
      controller.dispose();
      return;
    }

    final updated = await ApiService.respondToReview(review.id, controller.text.trim());
    controller.dispose();
    if (!mounted) return;
    if (updated == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to send response')));
      return;
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Text('Barber:', style: TextStyle(color: Colors.grey)),
              const SizedBox(width: 12),
              if (_barbers.isEmpty)
                const Text('No barbers found', style: TextStyle(color: Colors.grey))
              else
                DropdownButton<String>(
                  value: _barberId,
                  dropdownColor: Colors.black87,
                  items: _barbers
                      .map((b) => DropdownMenuItem(value: b.id, child: Text(b.fullName)))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => _barberId = v);
                    _load();
                  },
                ),
              const Spacer(),
              FilterChip(
                label: const Text('Pending only'),
                selected: _pendingOnly,
                onSelected: (v) {
                  setState(() => _pendingOnly = v);
                  _load();
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: Colors.amber))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _reviews.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: const [
                            SizedBox(height: 80),
                            Center(child: Text('No reviews for this barber', style: TextStyle(color: Colors.grey))),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _reviews.length,
                          itemBuilder: (context, index) {
                            final r = _reviews[index];
                            return Card(
                              margin: const EdgeInsets.only(bottom: 12),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(r.customerName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                        Row(
                                          children: [
                                            if (r.status != null)
                                              Padding(
                                                padding: const EdgeInsets.only(right: 8),
                                                child: Text(r.status!, style: const TextStyle(color: Colors.grey, fontSize: 11)),
                                              ),
                                            Text('★ ${r.overallRating.toStringAsFixed(1)}', style: const TextStyle(color: Colors.amber)),
                                          ],
                                        ),
                                      ],
                                    ),
                                    if (r.status == 'PENDING' && _canModerate) ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          TextButton(onPressed: () => _moderate(r, 'APPROVED'), child: const Text('Approve')),
                                          TextButton(onPressed: () => _moderate(r, 'HIDDEN'), child: const Text('Hide')),
                                        ],
                                      ),
                                    ],
                                    Text(
                                      'Haircut ${r.haircutRating} • Clean ${r.cleanlinessRating} • Wait ${r.waitTimeRating}',
                                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                                    ),
                                    if (r.comment != null && r.comment!.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(r.comment!),
                                    ],
                                    if (r.ownerResponse != null && r.ownerResponse!.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(color: Colors.amber.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                                        child: Text('Owner: ${r.ownerResponse!}', style: const TextStyle(color: Colors.amber, fontSize: 13)),
                                      ),
                                    ] else if (_canRespond) ...[
                                      const SizedBox(height: 8),
                                      TextButton.icon(
                                        onPressed: () => _respond(r),
                                        icon: const Icon(Icons.reply, size: 16),
                                        label: const Text('Respond'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }
}
