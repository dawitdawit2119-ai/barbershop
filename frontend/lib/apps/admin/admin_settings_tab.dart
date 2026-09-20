import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../auth/account_settings_screen.dart';

class AdminSettingsTab extends StatefulWidget {
  const AdminSettingsTab({super.key});

  @override
  State<AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends State<AdminSettingsTab> {
  OrgSettings? _settings;
  bool _loading = true;
  final _controllers = <String, TextEditingController>{};

  static const _labels = {
    'tax_rate_percent': 'Tax rate (%)',
    'booking_buffer_minutes': 'Booking buffer (minutes)',
    'review_auto_approve': 'Auto-approve reviews (true/false)',
    'cancellation_notice_hours': 'Cancellation notice (hours)',
    'loyalty_points_per_etb': 'Loyalty points per ETB',
    'booking_deposit_percent': 'Booking deposit (%)',
    'marketing_enabled': 'Marketing automation enabled (true/false)',
    'marketing_rebooking_days': 'Default rebooking days threshold',
    'pricing_weekend_surcharge_etb': 'Weekend surcharge (ETB)',
    'pricing_vip_surcharge_etb': 'VIP barber surcharge (ETB)',
    'pricing_offpeak_discount_etb': 'Off-peak discount (ETB)',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    _settings = await ApiService.getOrgSettings();
    if (_settings != null) {
      for (final entry in _settings!.values.entries) {
        _controllers.putIfAbsent(entry.key, () => TextEditingController(text: entry.value));
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final values = _controllers.map((k, c) => MapEntry(k, c.text.trim()));
    final result = await ApiService.updateOrgSettings(values);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Settings saved' : (result.error ?? 'Save failed'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    if (_settings == null) {
      return const Center(child: Text('Settings unavailable', style: TextStyle(color: Colors.grey)));
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          color: Colors.grey.shade900,
          margin: const EdgeInsets.only(bottom: 16),
          child: ListTile(
            leading: const Icon(Icons.security, color: Colors.amber),
            title: const Text('Account & security'),
            subtitle: const Text('Sessions and email verification'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountSettingsScreen())),
          ),
        ),
        ..._settings!.values.keys.map((key) {
          final controller = _controllers[key] ?? TextEditingController(text: _settings!.values[key] ?? '');
          _controllers[key] = controller;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: _labels[key] ?? key,
                filled: true,
                fillColor: Colors.grey.shade900,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
          onPressed: _save,
          child: const Text('Save settings', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }
}
