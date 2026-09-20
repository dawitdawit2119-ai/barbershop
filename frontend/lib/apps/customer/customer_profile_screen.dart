import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/customer_profile_state.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_widgets.dart';
import '../auth/account_settings_screen.dart';

class CustomerProfileScreen extends StatefulWidget {
  const CustomerProfileScreen({super.key});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _preferredStyleCtrl = TextEditingController();
  String _preferredPayment = 'TELEBIRR';
  String? _faceShape;
  String? _hairType;
  String? _maintenanceLevel;
  bool _loading = false;
  bool _initialized = false;
  bool _passportLoaded = false;

  static const _paymentOptions = ['TELEBIRR', 'CBE_BIRR', 'CASH', 'CHAPA'];
  static const _faceShapes = ['oval', 'round', 'square', 'heart', 'diamond'];
  static const _hairTypes = ['straight', 'wavy', 'curly', 'coily'];
  static const _maintenanceLevels = ['low', 'medium', 'high'];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _preferredStyleCtrl.dispose();
    super.dispose();
  }

  void _initFromProfile(CustomerProfileState profileState) {
    if (_initialized || profileState.profile == null) return;
    final p = profileState.profile!;
    _nameCtrl.text = p.fullName;
    _phoneCtrl.text = p.phone;
    _preferredPayment = p.preferredPayment ?? 'TELEBIRR';
    _initialized = true;
    _loadPassport(profileState);
  }

  Future<void> _loadPassport(CustomerProfileState profileState) async {
    if (_passportLoaded) return;
    final session = context.read<AuthState>().session;
    final customerId = profileState.customerId(session);
    if (customerId.isEmpty) return;
    final passport = await ApiService.getCustomerPassport(customerId);
    if (!mounted || passport == null) return;
    setState(() {
      _faceShape = passport.faceShape;
      _hairType = passport.hairType;
      _maintenanceLevel = passport.maintenanceLevel;
      _preferredStyleCtrl.text = passport.preferredStyle ?? '';
      _passportLoaded = true;
    });
  }

  Future<void> _save() async {
    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final customerId = profileState.customerId(session);
    if (customerId.isEmpty) return;

    if (_nameCtrl.text.trim().isEmpty || _phoneCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Name and phone are required')),
      );
      return;
    }

    setState(() => _loading = true);
    final result = await profileState.updateProfile(
      customerId: customerId,
      fullName: _nameCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      preferredPayment: _preferredPayment,
    );
    await ApiService.updateCustomerPassport(
      customerId: customerId,
      faceShape: _faceShape,
      hairType: _hairType,
      preferredStyle: _preferredStyleCtrl.text.trim().isEmpty ? null : _preferredStyleCtrl.text.trim(),
      maintenanceLevel: _maintenanceLevel,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Profile saved' : (result.error ?? 'Save failed'))),
    );
    if (result.isSuccess) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final profileState = context.watch<CustomerProfileState>();
    _initFromProfile(profileState);

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Your profile'),
      ),
      body: profileState.loading && profileState.profile == null
          ? const Center(child: CircularProgressIndicator(color: KemekemColors.goldBright))
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Full name'),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _preferredPayment,
                    decoration: const InputDecoration(labelText: 'Preferred payment'),
                    items: _paymentOptions
                        .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                        .toList(),
                    onChanged: (v) => setState(() => _preferredPayment = v ?? _preferredPayment),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _faceShape ?? '',
                    decoration: const InputDecoration(labelText: 'Face shape'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Not set')),
                      ..._faceShapes.map((v) => DropdownMenuItem(value: v, child: Text(v))),
                    ],
                    onChanged: (v) => setState(() => _faceShape = (v == null || v.isEmpty) ? null : v),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _hairType ?? '',
                    decoration: const InputDecoration(labelText: 'Hair type'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Not set')),
                      ..._hairTypes.map((v) => DropdownMenuItem(value: v, child: Text(v))),
                    ],
                    onChanged: (v) => setState(() => _hairType = (v == null || v.isEmpty) ? null : v),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _maintenanceLevel ?? '',
                    decoration: const InputDecoration(labelText: 'Maintenance level'),
                    items: [
                      const DropdownMenuItem(value: '', child: Text('Not set')),
                      ..._maintenanceLevels.map((v) => DropdownMenuItem(value: v, child: Text(v))),
                    ],
                    onChanged: (v) => setState(() => _maintenanceLevel = (v == null || v.isEmpty) ? null : v),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _preferredStyleCtrl,
                    decoration: const InputDecoration(labelText: 'Preferred style'),
                  ),
                  if (profileState.profile != null) ...[
                    const SizedBox(height: 20),
                    Text(
                      '${profileState.profile!.totalVisits} visits with Kemekem',
                      style: const TextStyle(color: KemekemColors.textMuted, fontSize: 13),
                    ),
                  ],
                  const SizedBox(height: 24),
                  KBentoTile(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AccountSettingsScreen()),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.security_rounded, color: KemekemColors.goldBright),
                      title: Text('Account & security'),
                      subtitle: Text('Sessions, email verification'),
                      trailing: Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
                    ),
                  ),
                  const Spacer(),
                  KPrimaryButton(label: 'Save profile', loading: _loading, onPressed: _save),
                ],
              ),
            ),
    );
  }
}
