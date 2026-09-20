import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';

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
    final overview = await ApiService.getOrganizationOverview();
    if (!mounted) return;
    setState(() {
      _overview = overview;
      _loading = false;
      if (overview == null) {
        _error = 'Cannot reach backend. Run: make up && make boot-backend';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }
    if (_error != null && _overview == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    final overview = _overview;
    if (overview == null) {
      return const Center(child: Text('No branch data available', style: TextStyle(color: Colors.grey)));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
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
                    Text(
                      '${overview.totalRevenueEtb.toStringAsFixed(0)} ETB',
                      style: const TextStyle(color: Colors.amber, fontSize: 32, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      '${overview.totalBookings} appointments across ${overview.branches.length} branches',
                      style: const TextStyle(color: Colors.white60, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text('Branch Performance Breakdown', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...overview.branches.map(_buildBranchRow),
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
      color: Colors.grey.shade900,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Colors.green.withValues(alpha: 0.2),
          child: const Icon(Icons.store, color: Colors.green),
        ),
        title: Text(branch.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${branch.appointmentsToday} appts • Queue: ${branch.queueSize} • ~$occupancy% busy'),
        trailing: Text(
          '${branch.todayRevenueEtb.toStringAsFixed(0)} ETB',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.amber),
        ),
      ),
    );
  }
}
