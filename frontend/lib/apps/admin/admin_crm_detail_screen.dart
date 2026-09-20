import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';

class AdminCrmDetailScreen extends StatefulWidget {
  final String customerId;

  const AdminCrmDetailScreen({super.key, required this.customerId});

  @override
  State<AdminCrmDetailScreen> createState() => _AdminCrmDetailScreenState();
}

class _AdminCrmDetailScreenState extends State<AdminCrmDetailScreen> {
  CrmCustomerProfile? _profile;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await AdminApi.getCrmCustomer(widget.customerId);
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_profile?.fullName ?? 'Customer')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _profile == null
              ? const Center(child: Text('Customer not found'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ListTile(title: const Text('Phone'), subtitle: Text(_profile!.phone)),
                    ListTile(title: const Text('Segment'), subtitle: Text(_profile!.segment)),
                    ListTile(title: const Text('Visits'), subtitle: Text('${_profile!.totalVisits}')),
                    ListTile(title: const Text('Lifetime value'), subtitle: Text('${_profile!.lifetimeValueEtb.toStringAsFixed(0)} ETB')),
                    ListTile(title: const Text('Avg spend'), subtitle: Text('${_profile!.averageSpendEtb.toStringAsFixed(0)} ETB')),
                    ListTile(title: const Text('Favorite barber'), subtitle: Text(_profile!.favoriteBarberName ?? '—')),
                    ListTile(title: const Text('Loyalty'), subtitle: Text('${_profile!.loyaltyTier} · ${_profile!.loyaltyPoints} pts')),
                  ],
                ),
    );
  }
}
