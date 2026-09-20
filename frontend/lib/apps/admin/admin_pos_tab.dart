import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';

class AdminPosTab extends StatefulWidget {
  const AdminPosTab({super.key});

  @override
  State<AdminPosTab> createState() => _AdminPosTabState();
}

class _AdminPosTabState extends State<AdminPosTab> {
  List<AdminBarberDto> _barbers = [];
  List<CrmCustomerProfile> _customers = [];
  List<InventoryItemSummary> _products = [];
  CashDrawerStatus? _drawer;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final results = await Future.wait([
      ApiService.listAdminBarbers(branchId),
      ApiService.listCrmCustomers(),
      ApiService.getBranchInventory(branchId),
      ApiService.getCurrentCashDrawer(branchId),
    ]);
    if (mounted) {
      setState(() {
        _barbers = results[0] as List<AdminBarberDto>;
        _customers = results[1] as List<CrmCustomerProfile>;
        _products = (results[2] as List<InventoryItemSummary>)
            .where((i) => i.category.toUpperCase() == 'PRODUCT' && i.quantity > 0)
            .toList();
        _drawer = results[3] as CashDrawerStatus?;
        _loading = false;
      });
    }
  }

  String _fmt(double v) =>
      v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2);

  Future<void> _openDrawer() async {
    final balanceCtrl = TextEditingController(text: '500');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Open cash drawer'),
        content: TextField(
          controller: balanceCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Opening balance (ETB)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Open')),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final result = await ApiService.openCashDrawer(
      branchId: branchId,
      openingBalanceEtb: double.tryParse(balanceCtrl.text.trim()) ?? 0,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Drawer opened' : (result.error ?? 'Failed to open drawer'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _cashMovement({required bool cashIn}) async {
    final drawer = _drawer;
    if (drawer == null || !drawer.isOpen) return;

    final amountCtrl = TextEditingController();
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: Text(cashIn ? 'Cash in' : 'Cash out'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount (ETB)'),
            ),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Reason'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: Text(cashIn ? 'Add' : 'Remove')),
        ],
      ),
    );

    if (ok != true || !mounted) return;
    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
    final result = cashIn
        ? await ApiService.cashDrawerIn(
            drawerId: drawer.id,
            amountEtb: amount,
            reason: reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim(),
          )
        : await ApiService.cashDrawerOut(
            drawerId: drawer.id,
            amountEtb: amount,
            reason: reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim(),
          );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? (cashIn ? 'Cash in recorded' : 'Cash out recorded') : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) {
      setState(() => _drawer = result.data);
    }
  }

  Future<void> _closeDrawer() async {
    final drawer = _drawer;
    if (drawer == null || !drawer.isOpen) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No open drawer for this branch')),
      );
      return;
    }

    final balanceCtrl = TextEditingController(text: _fmt(drawer.expectedCashEtb));
    final notesCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('Close cash drawer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Expected: ${_fmt(drawer.expectedCashEtb)} ETB',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              'Opening ${_fmt(drawer.openingBalanceEtb)} + sales ${_fmt(drawer.cashSalesEtb)}'
              ' + in ${_fmt(drawer.cashInEtb)} − out ${_fmt(drawer.cashOutEtb)}'
              ' − refunds ${_fmt(drawer.cashRefundsEtb)}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: balanceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Physical cash count (ETB)'),
            ),
            TextField(
              controller: notesCtrl,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Close')),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final actual = double.tryParse(balanceCtrl.text.trim()) ?? 0;
    final result = await AdminApi.closeCashDrawer(
      drawerId: drawer.id,
      branchId: branchId,
      closingBalanceEtb: actual,
      notes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
    );

    if (!mounted) return;
    if (result.isSuccess && result.data != null) {
      final closed = result.data!;
      final variance = closed.varianceEtb ?? (actual - drawer.expectedCashEtb);
      final sign = variance >= 0 ? '+' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Closed. Expected ${_fmt(closed.expectedCashEtb)} · '
            'Actual ${_fmt(closed.actualCashEtb ?? actual)} · '
            'Variance $sign${_fmt(variance)} ETB'
            '${closed.closedByName != null ? ' · by ${closed.closedByName}' : ''}',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
      _load();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Failed to close drawer')),
      );
    }
  }

  Future<void> _walkInCheckout() async {
    if (_barbers.isEmpty || _customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need at least one barber and customer')),
      );
      return;
    }

    String barberId = _barbers.first.id;
    String customerId = _customers.first.id;
    String paymentMethod = 'CASH';
    bool splitTender = false;
    String mobileMethod = 'TELEBIRR';
    final amountCtrl = TextEditingController(text: '0');
    final cashCtrl = TextEditingController(text: '0');
    final mobileCtrl = TextEditingController(text: '0');
    final selectedProducts = <String, int>{};

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          double productTotal = 0;
          for (final entry in selectedProducts.entries) {
            final item = _products.where((p) => p.id == entry.key).firstOrNull;
            if (item != null) productTotal += item.priceEtb * entry.value;
          }
          final service = double.tryParse(amountCtrl.text.trim()) ?? 0;
          final grand = service + productTotal;
          return AlertDialog(
            backgroundColor: Colors.grey.shade900,
            title: const Text('Walk-in POS checkout'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: customerId,
                    decoration: const InputDecoration(labelText: 'Customer'),
                    items: _customers.map((c) => DropdownMenuItem(value: c.id, child: Text(c.fullName))).toList(),
                    onChanged: (v) => setDialogState(() => customerId = v ?? customerId),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: barberId,
                    decoration: const InputDecoration(labelText: 'Barber'),
                    items: _barbers.map((b) => DropdownMenuItem(value: b.id, child: Text(b.fullName))).toList(),
                    onChanged: (v) => setDialogState(() => barberId = v ?? barberId),
                  ),
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Service amount (ETB)'),
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  if (_products.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Align(alignment: Alignment.centerLeft, child: Text('Products', style: TextStyle(fontWeight: FontWeight.bold))),
                    ..._products.take(8).map((p) {
                      final qty = selectedProducts[p.id] ?? 0;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${p.name} (${p.priceEtb.toStringAsFixed(0)} ETB)'),
                        subtitle: Text('Stock ${p.quantity}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline, size: 18),
                              onPressed: qty <= 0
                                  ? null
                                  : () => setDialogState(() {
                                        if (qty <= 1) {
                                          selectedProducts.remove(p.id);
                                        } else {
                                          selectedProducts[p.id] = qty - 1;
                                        }
                                      }),
                            ),
                            Text('$qty'),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline, size: 18),
                              onPressed: qty >= p.quantity
                                  ? null
                                  : () => setDialogState(() => selectedProducts[p.id] = qty + 1),
                            ),
                          ],
                        ),
                      );
                    }),
                    Text('Products subtotal: ${productTotal.toStringAsFixed(0)} ETB', style: const TextStyle(color: Colors.amber)),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Split tender', style: TextStyle(fontSize: 14)),
                    subtitle: Text('Total ${grand.toStringAsFixed(0)} ETB'),
                    value: splitTender,
                    onChanged: (v) => setDialogState(() {
                      splitTender = v;
                      if (v) {
                        final half = (grand / 2).floorToDouble();
                        cashCtrl.text = half.toStringAsFixed(0);
                        mobileCtrl.text = (grand - half).toStringAsFixed(0);
                      }
                    }),
                  ),
                  if (!splitTender)
                    Wrap(
                      spacing: 8,
                      children: ['CASH', 'TELEBIRR', 'CBE_BIRR', 'CHAPA']
                          .map((m) => ChoiceChip(
                                label: Text(m),
                                selected: paymentMethod == m,
                                onSelected: (_) => setDialogState(() => paymentMethod = m),
                              ))
                          .toList(),
                    )
                  else ...[
                    Wrap(
                      spacing: 8,
                      children: ['TELEBIRR', 'CBE_BIRR']
                          .map((m) => ChoiceChip(
                                label: Text(m),
                                selected: mobileMethod == m,
                                onSelected: (_) => setDialogState(() => mobileMethod = m),
                              ))
                          .toList(),
                    ),
                    TextField(controller: cashCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cash ETB')),
                    TextField(controller: mobileCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Mobile ETB')),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Charge')),
            ],
          );
        },
      ),
    );

    if (ok != true || !mounted) return;

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final service = double.tryParse(amountCtrl.text.trim()) ?? 0;
    final items = selectedProducts.entries.map((e) => {'inventoryItemId': e.key, 'quantity': e.value}).toList();
    double productTotal = 0;
    for (final e in selectedProducts.entries) {
      final item = _products.where((p) => p.id == e.key).firstOrNull;
      if (item != null) productTotal += item.priceEtb * e.value;
    }
    final grand = service + productTotal;
    List<Map<String, dynamic>>? tenders;
    var method = paymentMethod;
    if (splitTender) {
      final cash = double.tryParse(cashCtrl.text.trim()) ?? 0;
      final mobile = double.tryParse(mobileCtrl.text.trim()) ?? 0;
      if ((cash + mobile - grand).abs() > 0.5) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Split must equal total')));
        return;
      }
      tenders = [
        if (cash > 0) {'method': 'CASH', 'amount': cash},
        if (mobile > 0) {'method': mobileMethod, 'amount': mobile},
      ];
      method = 'SPLIT';
    }

    final result = await ApiService.posCheckout(
      branchId: branchId,
      customerId: customerId,
      barberId: barberId,
      subtotal: service,
      paymentMethod: method,
      items: items.isEmpty ? null : items,
      tenders: tenders,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'POS sale recorded' : (result.error ?? 'Checkout failed'))),
    );
    if (result.isSuccess) _load();
  }

  Widget _drawerSummary() {
    final d = _drawer;
    if (d == null || !d.isOpen) {
      return Card(
        color: Colors.grey.shade900,
        child: const ListTile(
          leading: Icon(Icons.lock_open, color: Colors.grey),
          title: Text('No open drawer'),
          subtitle: Text('Open the till with an opening balance to start the shift'),
        ),
      );
    }
    return Card(
      color: Colors.grey.shade900,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.account_balance_wallet, color: Colors.amber),
                const SizedBox(width: 8),
                const Text('Open drawer', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const Spacer(),
                Text('Expected ${_fmt(d.expectedCashEtb)} ETB',
                    style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Opening ${_fmt(d.openingBalanceEtb)} · Sales ${_fmt(d.cashSalesEtb)} · '
              'In ${_fmt(d.cashInEtb)} · Out ${_fmt(d.cashOutEtb)} · Refunds ${_fmt(d.cashRefundsEtb)}',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            ),
            if (d.openedByName != null)
              Text('Opened by ${d.openedByName}', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    final open = _drawer?.isOpen == true;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _drawerSummary(),
        const SizedBox(height: 10),
        if (!open)
          Card(
            color: Colors.grey.shade900,
            child: ListTile(
              leading: const Icon(Icons.point_of_sale, color: Colors.amber),
              title: const Text('Open cash drawer'),
              subtitle: const Text('Start of shift · set opening balance'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _openDrawer,
            ),
          )
        else ...[
          Card(
            color: Colors.grey.shade900,
            child: ListTile(
              leading: const Icon(Icons.add_circle_outline, color: Colors.amber),
              title: const Text('Cash in'),
              subtitle: const Text('Add float or change to the drawer'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _cashMovement(cashIn: true),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: Colors.grey.shade900,
            child: ListTile(
              leading: const Icon(Icons.remove_circle_outline, color: Colors.amber),
              title: const Text('Cash out'),
              subtitle: const Text('Remove cash (payout, bank drop)'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _cashMovement(cashIn: false),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: Colors.grey.shade900,
            child: ListTile(
              leading: const Icon(Icons.lock, color: Colors.amber),
              title: const Text('Close cash drawer'),
              subtitle: const Text('Count physical cash · record variance'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _closeDrawer,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Card(
          color: Colors.grey.shade900,
          child: ListTile(
            leading: const Icon(Icons.receipt_long, color: Colors.amber),
            title: const Text('Walk-in sale'),
            subtitle: const Text('Product or service without appointment'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _walkInCheckout,
          ),
        ),
      ],
    );
  }
}
