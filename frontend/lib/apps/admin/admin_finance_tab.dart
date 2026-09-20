import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/auth_state.dart';

class AdminFinanceTab extends StatefulWidget {
  const AdminFinanceTab({super.key});

  @override
  State<AdminFinanceTab> createState() => _AdminFinanceTabState();
}

class _AdminFinanceTabState extends State<AdminFinanceTab> {
  FinanceSummary? _summary;
  List<ExpenseItem> _expenses = [];
  List<TaxFilingItem> _filings = [];
  bool _loading = true;

  bool get _canManageExpenses {
    final session = context.read<AuthState>().session;
    return session?.access.canManageFinance == true;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: 30));
    final results = await Future.wait([
      AdminApi.getFinanceSummary(start, end),
      AdminApi.listExpenses(start, end),
      AdminApi.listTaxFilings(),
    ]);
    if (!mounted) return;
    setState(() {
      _summary = results[0] as FinanceSummary?;
      _expenses = results[1] as List<ExpenseItem>;
      _filings = results[2] as List<TaxFilingItem>;
      _loading = false;
    });
  }

  Future<void> _addExpense() async {
    final descCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    String category = 'RENT';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Add expense'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: category,
              items: const [
                DropdownMenuItem(value: 'RENT', child: Text('RENT')),
                DropdownMenuItem(value: 'UTILITIES', child: Text('UTILITIES')),
                DropdownMenuItem(value: 'PAYROLL', child: Text('PAYROLL')),
                DropdownMenuItem(value: 'SUPPLIES', child: Text('SUPPLIES')),
                DropdownMenuItem(value: 'MARKETING', child: Text('MARKETING')),
                DropdownMenuItem(value: 'OTHER', child: Text('OTHER')),
              ],
              onChanged: (v) => category = v ?? category,
              decoration: const InputDecoration(labelText: 'Category'),
            ),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount ETB'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    if (amount <= 0) return;
    final today = DateTime.now().toIso8601String().split('T').first;
    final result = await AdminApi.createExpense(
      category: category,
      description: descCtrl.text.trim(),
      amountEtb: amount,
      expenseDate: today,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Expense saved' : (result.error ?? 'Save failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _prepareFiling() async {
    final end = DateTime.now();
    final start = end.subtract(const Duration(days: 30));
    final result = await AdminApi.prepareTaxFiling(start, end);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Tax record prepared (internal only)' : (result.error ?? 'Prepare failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _markFiled(TaxFilingItem filing) async {
    final result = await AdminApi.markTaxFiled(filing.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? 'Marked recorded internally — not submitted to a tax authority'
              : (result.error ?? 'Update failed'),
        ),
      ),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    final summary = _summary;
    if (summary == null) {
      return const Center(child: Text('Finance data unavailable', style: TextStyle(color: Colors.grey)));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.grey.shade900,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Shop finance scope', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
                  SizedBox(height: 6),
                  Text(
                    'Revenue · Expenses · Payments · Refunds · Commissions · Payroll · '
                    'Branch profitability · Cash reconciliation · Tax-related records · Reports',
                    style: TextStyle(fontSize: 12, color: Colors.white70, height: 1.35),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Not a full accounting package. External tax e-filing is unsupported until a government integration exists.',
                    style: TextStyle(fontSize: 12, color: Colors.white54, height: 1.35),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _metricCard('Gross revenue (30d)', '${summary.grossRevenueEtb.toStringAsFixed(0)} ETB'),
          _metricCard('Net revenue', '${summary.netRevenueEtb.toStringAsFixed(0)} ETB'),
          _metricCard('OpEx', '${summary.operatingExpensesEtb.toStringAsFixed(0)} ETB'),
          _metricCard('Tax collected', '${summary.taxEtb.toStringAsFixed(0)} ETB'),
          _metricCard('Procurement costs', '${summary.procurementCostsEtb.toStringAsFixed(0)} ETB'),
          _metricCard('Est. profit', '${summary.estimatedProfitEtb.toStringAsFixed(0)} ETB', highlight: true),
          const SizedBox(height: 16),
          const Text('Branch profitability', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
          const SizedBox(height: 8),
          ...summary.branches.map(
            (b) => Card(
              color: Colors.grey.shade900,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(b.branchName),
                subtitle: Text('${b.orderCount} orders'),
                trailing: Text('${b.estimatedProfitEtb.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.greenAccent)),
                onTap: () async {
                  final end = DateTime.now();
                  final start = end.subtract(const Duration(days: 30));
                  final pnl = await AdminApi.getBranchPnl(b.branchId, start, end);
                  if (!context.mounted || pnl == null) return;
                  showDialog(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: Text(pnl.branchName),
                      content: Text(
                        'Gross: ${pnl.grossRevenueEtb.toStringAsFixed(0)} ETB\n'
                        'Net: ${pnl.netRevenueEtb.toStringAsFixed(0)} ETB\n'
                        'Est. profit: ${pnl.estimatedProfitEtb.toStringAsFixed(0)} ETB',
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text('Operating expenses', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
              ),
              if (_canManageExpenses)
                TextButton.icon(
                  onPressed: _addExpense,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
            ],
          ),
          if (_expenses.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No expenses in this period', style: TextStyle(color: Colors.grey)),
            )
          else
            ..._expenses.map(
              (e) => ListTile(
                dense: true,
                title: Text('${e.category} · ${e.description ?? '—'}'),
                subtitle: Text(e.expenseDate),
                trailing: Text('${e.amountEtb.toStringAsFixed(0)} ETB'),
              ),
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text('Tax-related records', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
              ),
              if (_canManageExpenses)
                TextButton(onPressed: _prepareFiling, child: const Text('Prepare 30d')),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Internal bookkeeping only — does not file with a tax authority.',
              style: TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ),
          if (_filings.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('No tax records yet', style: TextStyle(color: Colors.grey)),
            )
          else
            ..._filings.map(
              (f) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${f.periodStart} → ${f.periodEnd}'),
                  subtitle: Text(
                    'Due ${f.taxDueEtb.toStringAsFixed(0)} ETB · '
                    '${f.status == 'FILED' ? 'Recorded (internal)' : f.status}',
                  ),
                  trailing: f.status == 'DRAFT' && _canManageExpenses
                      ? TextButton(onPressed: () => _markFiled(f), child: const Text('Mark recorded'))
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _metricCard(String label, String value, {bool highlight = false}) {
    return Card(
      color: highlight ? Colors.indigo.shade900 : Colors.grey.shade900,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 13)),
        trailing: Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: highlight ? Colors.amber : Colors.white, fontSize: 16)),
      ),
    );
  }
}
