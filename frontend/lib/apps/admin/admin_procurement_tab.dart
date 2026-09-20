import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';

class _PoLineDraft {
  String? itemId;
  final qtyCtrl = TextEditingController(text: '10');
  final costCtrl = TextEditingController(text: '50');

  void dispose() {
    qtyCtrl.dispose();
    costCtrl.dispose();
  }
}

class AdminProcurementTab extends StatefulWidget {
  const AdminProcurementTab({super.key});

  @override
  State<AdminProcurementTab> createState() => _AdminProcurementTabState();
}

class _AdminProcurementTabState extends State<AdminProcurementTab> {
  List<Supplier> _suppliers = [];
  List<PurchaseOrder> _orders = [];
  List<InventoryItemSummary> _inventory = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool get _canManage {
    final session = context.read<AuthState>().session;
    return session?.access.canManageProcurement == true;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final results = await Future.wait([
      ApiService.getSuppliers(),
      ApiService.getPurchaseOrders(),
      ApiService.getBranchInventory(branchId),
    ]);
    if (!mounted) return;
    setState(() {
      _suppliers = results[0] as List<Supplier>;
      _orders = results[1] as List<PurchaseOrder>;
      _inventory = results[2] as List<InventoryItemSummary>;
      _loading = false;
    });
  }

  Future<void> _showCreateSupplierDialog() async {
    final nameCtrl = TextEditingController();
    final contactCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('New supplier'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
            TextField(controller: contactCtrl, decoration: const InputDecoration(labelText: 'Contact name')),
            TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Phone')),
            TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Email')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );

    if (ok != true || nameCtrl.text.trim().isEmpty || !mounted) return;

    final result = await ApiService.createSupplier(
      name: nameCtrl.text.trim(),
      contactName: contactCtrl.text.trim(),
      phone: phoneCtrl.text.trim(),
      email: emailCtrl.text.trim(),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Supplier created' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _showCreatePoDialog() async {
    if (_suppliers.isEmpty || _inventory.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need suppliers and inventory items first')),
      );
      return;
    }

    String? supplierId = _suppliers.first.id;
    final lines = [_PoLineDraft()..itemId = _inventory.first.id];

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: const Text('Create Purchase Order', style: TextStyle(color: Colors.amber)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: supplierId,
                  dropdownColor: Colors.black87,
                  decoration: const InputDecoration(labelText: 'Supplier'),
                  items: _suppliers.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(),
                  onChanged: (v) => setDialogState(() => supplierId = v),
                ),
                const SizedBox(height: 12),
                ...lines.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final line = entry.value;
                  return Card(
                    color: Colors.black54,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text('Line ${idx + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              const Spacer(),
                              if (lines.length > 1)
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, size: 18),
                                  onPressed: () => setDialogState(() {
                                    lines[idx].dispose();
                                    lines.removeAt(idx);
                                  }),
                                ),
                            ],
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: line.itemId,
                            dropdownColor: Colors.black87,
                            decoration: const InputDecoration(labelText: 'Inventory item'),
                            items: _inventory.map((i) => DropdownMenuItem(value: i.id, child: Text(i.name))).toList(),
                            onChanged: (v) => setDialogState(() => line.itemId = v),
                          ),
                          TextField(
                            controller: line.qtyCtrl,
                            decoration: const InputDecoration(labelText: 'Quantity'),
                            keyboardType: TextInputType.number,
                          ),
                          TextField(
                            controller: line.costCtrl,
                            decoration: const InputDecoration(labelText: 'Unit cost (ETB)'),
                            keyboardType: TextInputType.number,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                TextButton.icon(
                  onPressed: () => setDialogState(() {
                    lines.add(_PoLineDraft()..itemId = _inventory.first.id);
                  }),
                  icon: const Icon(Icons.add),
                  label: const Text('Add line'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
          ],
        ),
      ),
    );

    if (created != true || supplierId == null) {
      for (final line in lines) {
        line.dispose();
      }
      return;
    }

    final poLines = lines
        .where((l) => l.itemId != null)
        .map((l) => {
              'inventoryItemId': l.itemId,
              'quantity': int.tryParse(l.qtyCtrl.text.trim()) ?? 1,
              'unitCostEtb': double.tryParse(l.costCtrl.text.trim()) ?? 0,
            })
        .toList();

    for (final line in lines) {
      line.dispose();
    }

    if (poLines.isEmpty || !mounted) return;

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final po = await ApiService.createMultiLinePurchaseOrder(
      branchId: branchId,
      supplierId: supplierId!,
      lines: poLines,
    );

    if (!mounted) return;
    if (po == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to create PO')));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Purchase order created')));
    _load();
  }

  Future<void> _receiveOrder(PurchaseOrder order) async {
    final received = await ApiService.receivePurchaseOrder(order.id);
    if (!mounted) return;
    if (received == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Receive failed')));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('PO ${order.id.substring(0, 8)} received')));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('PROCUREMENT', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 16)),
              if (_canManage)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      onPressed: _showCreateSupplierDialog,
                      icon: const Icon(Icons.local_shipping),
                      tooltip: 'Add supplier',
                    ),
                    ElevatedButton.icon(
                      onPressed: _showCreatePoDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Create PO'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Suppliers', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_suppliers.isEmpty)
            const Text('No suppliers', style: TextStyle(color: Colors.grey))
          else
            ..._suppliers.map(
              (s) => ListTile(
                dense: true,
                leading: const Icon(Icons.local_shipping, color: Colors.amber),
                title: Text(s.name),
                subtitle: Text('${s.contactName ?? ''} • ${s.phone}'),
              ),
            ),
          const SizedBox(height: 20),
          const Text('Purchase Orders', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_orders.isEmpty)
            const Text('No purchase orders', style: TextStyle(color: Colors.grey))
          else
            ..._orders.map(
              (o) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${o.inventoryItemName.isNotEmpty ? o.inventoryItemName : 'Item'} × ${o.quantityOrdered}'),
                  subtitle: Text('${o.supplierName} • ${o.totalCostEtb.toStringAsFixed(0)} ETB'),
                  trailing: o.status == 'ORDERED' && _canManage
                      ? TextButton(onPressed: () => _receiveOrder(o), child: const Text('Receive'))
                      : Text(o.status, style: TextStyle(color: o.status == 'RECEIVED' ? Colors.green : Colors.grey)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
