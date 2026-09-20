import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';

class AdminEconomicsTab extends StatefulWidget {
  const AdminEconomicsTab({super.key});

  @override
  State<AdminEconomicsTab> createState() => _AdminEconomicsTabState();
}

class _AdminEconomicsTabState extends State<AdminEconomicsTab> {
  List<StaffPayoutReport> _barberPayouts = [];
  bool _loading = true;
  String? _loadedBranchId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.watch<AppBranchState>().selectedBranchId;
    if (_loadedBranchId == branchId) return;
    _loadedBranchId = branchId;
    _load();
  }

  Future<void> _load() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    setState(() => _loading = true);

    final start = DateTime.now().subtract(const Duration(days: 30));
    final end = DateTime.now().add(const Duration(days: 1));
    final barbers = await ApiService.listAdminBarbers(branchId);
    final payoutResults = await Future.wait(
      barbers.map((barber) => ApiService.getStaffPayout(barber.id, start, end)),
    );
    final payouts = payoutResults.whereType<StaffPayoutReport>().toList();

    if (!mounted) return;
    setState(() {
      _barberPayouts = payouts;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: _barberPayouts.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 80),
                Center(child: Text('No staff economics data', style: TextStyle(color: Colors.grey))),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _barberPayouts.length,
              itemBuilder: (context, index) {
                final p = _barberPayouts[index];
                return Card(
                  color: Colors.grey.shade900,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(child: Text(p.barberName.isNotEmpty ? p.barberName[0] : '?')),
                    title: Text('${p.barberName} (${p.compensationType})'),
                    subtitle: Text('${p.totalRevenueGenerated.toStringAsFixed(0)} ETB revenue (30d)'),
                    trailing: Text(
                      '${p.calculatedPayout.toStringAsFixed(0)} ETB',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
