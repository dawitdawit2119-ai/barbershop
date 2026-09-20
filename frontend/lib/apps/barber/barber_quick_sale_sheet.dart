import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/theme/kemekem_theme.dart';

/// Quick walk-in sale from the chair — uses current client or phone lookup-or-create.
class BarberQuickSaleSheet extends StatefulWidget {
  final String barberId;
  final String? preferredCustomerId;
  final String? preferredCustomerName;
  final String? preferredCustomerPhone;

  const BarberQuickSaleSheet({
    super.key,
    required this.barberId,
    this.preferredCustomerId,
    this.preferredCustomerName,
    this.preferredCustomerPhone,
  });

  @override
  State<BarberQuickSaleSheet> createState() => _BarberQuickSaleSheetState();
}

class _BarberQuickSaleSheetState extends State<BarberQuickSaleSheet> {
  final _amountCtrl = TextEditingController(text: '250');
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+251');
  String _paymentMethod = 'CASH';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl.text = widget.preferredCustomerName ?? '';
    if (widget.preferredCustomerPhone != null && widget.preferredCustomerPhone!.isNotEmpty) {
      _phoneCtrl.text = widget.preferredCustomerPhone!;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _charge() async {
    setState(() => _busy = true);
    String? customerId = widget.preferredCustomerId;
    if (customerId == null || customerId.isEmpty) {
      final created = await ApiService.lookupOrCreateCustomer(
        phone: _phoneCtrl.text.trim(),
        fullName: _nameCtrl.text.trim().isEmpty ? 'Walk-in Guest' : _nameCtrl.text.trim(),
      );
      customerId = created?['id']?.toString();
    }
    if (customerId == null) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not resolve customer')));
      return;
    }

    if (!mounted) return;
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final result = await ApiService.posCheckout(
      branchId: branchId,
      customerId: customerId,
      barberId: widget.barberId,
      subtotal: double.tryParse(_amountCtrl.text.trim()) ?? 0,
      paymentMethod: _paymentMethod,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.pop(context, result.isSuccess);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Sale recorded' : (result.error ?? 'Sale failed'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPreferred = widget.preferredCustomerId != null && widget.preferredCustomerId!.isNotEmpty;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Quick sale', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 4),
          Text(
            hasPreferred ? 'Client: ${widget.preferredCustomerName ?? 'Current'}' : 'Walk-in client',
            style: const TextStyle(color: Colors.white54),
          ),
          const SizedBox(height: 16),
          if (!hasPreferred) ...[
            TextField(
              controller: _nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(labelText: 'Name', labelStyle: TextStyle(color: Colors.white54)),
            ),
            TextField(
              controller: _phoneCtrl,
              style: const TextStyle(color: Colors.white),
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone', labelStyle: TextStyle(color: Colors.white54)),
            ),
          ],
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(labelText: 'Amount (ETB)', labelStyle: TextStyle(color: Colors.white54)),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['CASH', 'TELEBIRR', 'CBE_BIRR']
                .map(
                  (m) => ChoiceChip(
                    label: Text(m),
                    selected: _paymentMethod == m,
                    selectedColor: KemekemColors.goldBright,
                    onSelected: (_) => setState(() => _paymentMethod = m),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
            onPressed: _busy ? null : _charge,
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Charge', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
