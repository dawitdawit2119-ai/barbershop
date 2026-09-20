import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';
import 'widgets/admin_states.dart';

class AdminOverviewTab extends StatefulWidget {
  const AdminOverviewTab({super.key});

  @override
  State<AdminOverviewTab> createState() => _AdminOverviewTabState();
}

class _AdminOverviewTabState extends State<AdminOverviewTab> {
  OrganizationOverview? _overview;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final overview = await ApiService.getOrganizationOverview();
      if (!mounted) return;
      setState(() {
        _overview = overview;
        if (overview == null) _error = UserMessages.cannotConnect;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = UserMessages.friendly(e.toString()));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const KSkeletonScreen(rows: 4);
    }
    final overview = _overview;
    if (overview == null) {
      return AdminErrorState(message: _error ?? UserMessages.genericFailure, onRetry: _load);
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            KFadeSlideIn(
              index: 0,
              child: Card(
                color: Colors.indigo.shade900,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'TODAY TOTAL REVENUE',
                        style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      KAnimatedNumber(
                        value: overview.totalRevenueEtb,
                        format: (v) => formatEtb(v),
                        style: TextStyle(color: KemekemColors.goldBright, fontSize: 32, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${overview.totalBookings} appointments across ${overview.branches.length} branches',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white60, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Branch Performance Breakdown', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (overview.branches.isEmpty)
              const SizedBox(
                height: 180,
                child: KEmptyState(
                  icon: Icons.store_outlined,
                  title: 'No branch data yet',
                  description: 'Branch performance appears here once bookings start coming in.',
                ),
              )
            else
              ...overview.branches.asMap().entries.map((e) => KFadeSlideIn(index: e.key + 1, child: _buildBranchRow(e.value))),
          ],
        ),
      ),
    );
  }

  Widget _buildBranchRow(BranchOverview branch) {
    final occupancy = branch.chairsCount > 0
        ? ((branch.queueSize + branch.completedToday) / branch.chairsCount * 10).clamp(0, 100).toInt()
        : 0;

    return Card(
      color: KemekemColors.surfaceElevated,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green.withValues(alpha: 0.2),
          child: const Icon(Icons.store, color: Colors.green),
        ),
        title: Text(branch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${branch.appointmentsToday} appts • Queue: ${branch.queueSize} • ~$occupancy% busy', maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Text(
          formatEtb(branch.todayRevenueEtb),
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: KemekemColors.goldBright),
        ),
      ),
    );
  }
}
