import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/deposit_payment_service.dart';

class AdminBillingTab extends StatefulWidget {
  const AdminBillingTab({super.key});

  @override
  State<AdminBillingTab> createState() => _AdminBillingTabState();
}

class _AdminBillingTabState extends State<AdminBillingTab> {
  SaasSubscription? _subscription;
  SaasUsageReport? _usage;
  List<SaasInvoice> _invoices = [];
  List<SaasPlan> _plans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      AdminApi.getSaasSubscription(),
      AdminApi.getSaasUsage(),
      AdminApi.getSaasInvoices(),
      ApiService.getSaasPlans(),
    ]);
    if (!mounted) return;
    setState(() {
      _subscription = results[0] as SaasSubscription?;
      _usage = results[1] as SaasUsageReport?;
      _invoices = results[2] as List<SaasInvoice>;
      _plans = results[3] as List<SaasPlan>;
      _loading = false;
    });
  }

  Future<void> _checkout(SaasPlan plan) async {
    final email = context.read<AuthState>().session?.email ?? '';
    final initiation = await AdminApi.saasCheckout(planId: plan.id, customerEmail: email);
    if (!mounted || initiation == null) return;
    await DepositPaymentService.launchExternalUrl(initiation.checkoutUrl);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_subscription != null)
          Card(
            child: ListTile(
              title: Text(_subscription!.planName),
              subtitle: Text('Status: ${_subscription!.status}'),
              trailing: _subscription!.renewsAt != null ? Text(_subscription!.renewsAt!.toLocal().toString().split(' ').first) : null,
            ),
          ),
        if (_usage != null)
          Card(
            child: ListTile(
              title: const Text('Usage'),
              subtitle: Text('${_usage!.branchCount}/${_usage!.maxBranches} branches · ${_usage!.barberCount}/${_usage!.maxBarbers} barbers'),
            ),
          ),
        const SizedBox(height: 12),
        const Text('Plans', style: TextStyle(fontWeight: FontWeight.bold)),
        ..._plans.map((p) => ListTile(
              title: Text(p.name),
              subtitle: Text('Up to ${p.maxBranches} branches'),
              trailing: Text('${p.monthlyPriceEtb.toStringAsFixed(0)} ETB'),
              onTap: () => _checkout(p),
            )),
        const SizedBox(height: 12),
        const Text('Invoices', style: TextStyle(fontWeight: FontWeight.bold)),
        ..._invoices.map((i) => ListTile(
              title: Text('${i.amountEtb.toStringAsFixed(0)} ETB'),
              subtitle: Text(i.status),
              trailing: Text(i.issuedAt?.toLocal().toString().split(' ').first ?? ''),
            )),
      ],
    );
  }
}
