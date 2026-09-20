import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/widgets/empty_state.dart';

class AdminPayrollTab extends StatefulWidget {
  const AdminPayrollTab({super.key});

  @override
  State<AdminPayrollTab> createState() => _AdminPayrollTabState();
}

class _AdminPayrollTabState extends State<AdminPayrollTab> {
  List<Map<String, dynamic>> _runs = [];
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
    final branchId = context.read<AppBranchState>().selectedBranchId;
    try {
      final runs = await ApiService.listPayrollRuns(branchId);
      if (!mounted) return;
      setState(() {
        _runs = runs;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _createRun() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: 30));
    final result = await ApiService.createPayrollRun(
      branchId: branchId,
      periodStart: start,
      periodEnd: end,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Payroll run created' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _approve(String id) async {
    final result = await ApiService.approvePayrollRun(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Approved' : (result.error ?? 'Approve failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _markPaid(String id) async {
    final result = await ApiService.markPayrollPaid(id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Marked paid' : (result.error ?? 'Update failed'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Colors.amber));
    if (_error != null) return KErrorBanner(message: _error!, onRetry: _load);

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Payroll runs', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                onPressed: _createRun,
                icon: const Icon(Icons.add),
                label: const Text('New period'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Builds payout lines from staff economics for the last 30 days, then approve and mark paid.',
            style: TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 16),
          if (_runs.isEmpty)
            const SizedBox(
              height: 280,
              child: KEmptyState(
                icon: Icons.payments_outlined,
                title: 'No payroll runs yet',
                description: 'Create a period to generate barber payout lines for approval.',
              ),
            )
          else
            ..._runs.map((run) {
              final lines = (run['lines'] as List<dynamic>? ?? []);
              final status = run['status']?.toString() ?? 'DRAFT';
              final total = (run['totalEtb'] as num?)?.toDouble() ?? 0;
              return Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 12),
                child: ExpansionTile(
                  title: Text('${run['periodStart']} → ${run['periodEnd']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('$status · ${total.toStringAsFixed(0)} ETB · ${lines.length} barbers'),
                  children: [
                    ...lines.map((raw) {
                      final line = Map<String, dynamic>.from(raw as Map);
                      return ListTile(
                        dense: true,
                        title: Text(line['barberName']?.toString() ?? 'Barber'),
                        trailing: Text('${(line['amountEtb'] as num?)?.toStringAsFixed(0) ?? '0'} ETB'),
                        subtitle: line['notes'] != null ? Text(line['notes'].toString()) : null,
                      );
                    }),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Row(
                        children: [
                          if (status == 'DRAFT')
                            TextButton(onPressed: () => _approve(run['id'].toString()), child: const Text('Approve')),
                          if (status == 'APPROVED')
                            TextButton(onPressed: () => _markPaid(run['id'].toString()), child: const Text('Mark paid')),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
