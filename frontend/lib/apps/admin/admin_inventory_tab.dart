import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';

class AdminInventoryTab extends StatefulWidget {
  const AdminInventoryTab({super.key});

  @override
  State<AdminInventoryTab> createState() => _AdminInventoryTabState();
}

class _AdminInventoryTabState extends State<AdminInventoryTab> {
  List<InventoryItemSummary> _inventory = [];
  bool _loading = true;
  String? _loadedBranchId;

  bool get _canManageInventory {
    final session = context.read<AuthState>().session;
    return session?.access.canManageInventory == true;
  }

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
    final inventory = await ApiService.getBranchInventory(branchId);
    if (!mounted) return;
    setState(() {
      _inventory = inventory;
      _loading = false;
    });
  }

  Future<void> _createItem() async {
    final nameCtrl = TextEditingController();
    final categoryCtrl = TextEditingController(text: 'PRODUCT');
    final qtyCtrl = TextEditingController(text: '10');
    final unitCtrl = TextEditingController(text: 'pcs');
    final thresholdCtrl = TextEditingController(text: '5');
    final priceCtrl = TextEditingController(text: '100');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: const Text('New inventory item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
              TextField(controller: categoryCtrl, decoration: const InputDecoration(labelText: 'Category (PRODUCT/CONSUMABLE)')),
              TextField(controller: qtyCtrl, decoration: const InputDecoration(labelText: 'Quantity'), keyboardType: TextInputType.number),
              TextField(controller: unitCtrl, decoration: const InputDecoration(labelText: 'Unit')),
              TextField(controller: thresholdCtrl, decoration: const InputDecoration(labelText: 'Min threshold'), keyboardType: TextInputType.number),
              TextField(controller: priceCtrl, decoration: const InputDecoration(labelText: 'Price ETB'), keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );

    if (ok != true || nameCtrl.text.trim().isEmpty || !mounted) return;

    final branchId = context.read<AppBranchState>().selectedBranchId;
    final result = await ApiService.createInventoryItem(
      branchId: branchId,
      name: nameCtrl.text.trim(),
      category: categoryCtrl.text.trim().isEmpty ? 'PRODUCT' : categoryCtrl.text.trim(),
      quantity: int.tryParse(qtyCtrl.text.trim()) ?? 0,
      unit: unitCtrl.text.trim().isEmpty ? 'pcs' : unitCtrl.text.trim(),
      minThreshold: int.tryParse(thresholdCtrl.text.trim()) ?? 5,
      priceEtb: double.tryParse(priceCtrl.text.trim()) ?? 0,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Item created' : (result.error ?? 'Create failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _adjustInventory(InventoryItemSummary item) async {
    final qtyCtrl = TextEditingController(text: '${item.quantity}');
    final thresholdCtrl = TextEditingController(text: '${item.minThreshold}');
    final priceCtrl = TextEditingController(text: item.priceEtb.toStringAsFixed(0));

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.grey.shade900,
        title: Text('Adjust ${item.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Quantity (${item.unit})'),
            ),
            TextField(
              controller: thresholdCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Min threshold'),
            ),
            TextField(
              controller: priceCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Price (ETB)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    final result = await ApiService.updateInventoryItem(
      itemId: item.id,
      quantity: int.tryParse(qtyCtrl.text.trim()),
      minThreshold: int.tryParse(thresholdCtrl.text.trim()),
      priceEtb: double.tryParse(priceCtrl.text.trim()),
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Inventory updated' : (result.error ?? 'Update failed'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: _inventory.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (_canManageInventory)
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      icon: const Icon(Icons.add, color: Colors.amber),
                      onPressed: _createItem,
                    ),
                  ),
                const SizedBox(height: 80),
                const Center(child: Text('No inventory items', style: TextStyle(color: Colors.grey))),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _inventory.length + (_canManageInventory ? 1 : 0),
              itemBuilder: (context, index) {
                if (_canManageInventory && index == 0) {
                  return Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      icon: const Icon(Icons.add, color: Colors.amber),
                      tooltip: 'Add item',
                      onPressed: _createItem,
                    ),
                  );
                }
                final item = _inventory[_canManageInventory ? index - 1 : index];
                return Card(
                  color: Colors.grey.shade900,
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    onTap: _canManageInventory ? () => _adjustInventory(item) : null,
                    leading: Icon(
                      item.lowStock ? Icons.warning : Icons.inventory_2,
                      color: item.lowStock ? Colors.orange : Colors.green,
                    ),
                    title: Text('${item.name} (${item.category})'),
                    subtitle: Text(
                      _canManageInventory
                          ? 'ETB ${item.priceEtb.toStringAsFixed(0)} • Threshold: ${item.minThreshold} ${item.unit} • Tap to adjust'
                          : 'ETB ${item.priceEtb.toStringAsFixed(0)} • Threshold: ${item.minThreshold} ${item.unit}',
                    ),
                    trailing: Text(
                      item.lowStock
                          ? '${item.quantity} ${item.unit} (Low Stock)'
                          : '${item.quantity} ${item.unit}',
                      style: TextStyle(
                        color: item.lowStock ? Colors.orange : Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
