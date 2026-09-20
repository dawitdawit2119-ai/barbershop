import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/api_service.dart';
import 'admin_crm_detail_screen.dart';

class AdminCrmTab extends StatefulWidget {
  const AdminCrmTab({super.key});

  @override
  State<AdminCrmTab> createState() => _AdminCrmTabState();
}

class _AdminCrmTabState extends State<AdminCrmTab> {
  List<CrmCustomerProfile> _customers = [];
  List<CrmSegment> _segments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.listCrmCustomers(),
      AdminApi.getCrmSegments(),
    ]);
    if (mounted) {
      setState(() {
        _customers = results[0] as List<CrmCustomerProfile>;
        _segments = results[1] as List<CrmSegment>;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_segments.isNotEmpty) ...[
            const Text('Segments', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
            const SizedBox(height: 8),
            ..._segments.map(
              (s) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(s.name),
                  subtitle: Text('${s.customerCount} customers'),
                  trailing: Text('${s.averageLifetimeValueEtb.toStringAsFixed(0)} ETB avg'),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Customers', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
            const SizedBox(height: 8),
          ],
          ..._customers.map(
            (c) => Card(
              color: Colors.grey.shade900,
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                title: Text(c.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${c.phone} • ${c.totalVisits} visits • ${c.lifetimeValueEtb.toStringAsFixed(0)} ETB LTV'),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(c.segment, style: const TextStyle(color: Colors.amber, fontSize: 11)),
                    if (c.lastVisitAt != null)
                      Text(DateFormat('MMM d').format(c.lastVisitAt!), style: const TextStyle(color: Colors.grey, fontSize: 10)),
                  ],
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AdminCrmDetailScreen(customerId: c.id)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
