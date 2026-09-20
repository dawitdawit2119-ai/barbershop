import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/config/api_config.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/services/auth_state.dart';

import '../../l10n/app_localizations.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _serverController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _showServerSettings = false;
  String _endpointLabel = ApiConfig.endpointLabel;

  static const _demoAccounts = [
    ('samuel@customer.et', 'Customer', Icons.person_outline_rounded),
    ('dawit@kemekem.et', 'Barber', Icons.content_cut_rounded),
    ('reception@kemekem.et', 'Reception', Icons.desk_rounded),
    ('cashier@kemekem.et', 'Cashier', Icons.point_of_sale_rounded),
    ('manager@kemekem.et', 'Branch manager', Icons.manage_accounts_outlined),
    ('admin@kemekem.et', 'Admin', Icons.admin_panel_settings_outlined),
    ('owner@kemekem.et', 'Owner', Icons.storefront_outlined),
    ('superadmin@barbershop.et', 'Platform', Icons.cloud_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _serverController.text = ApiConfig.endpointLabel;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _serverController.dispose();
    super.dispose();
  }

  Future<void> _saveServer() async {
    await ApiConfig.setRuntimeEndpoint(host: _serverController.text.trim());
    if (!mounted) return;
    setState(() {
      _endpointLabel = ApiConfig.endpointLabel;
      _serverController.text = _endpointLabel;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('API set to ${ApiConfig.baseUrl}')),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthState>();
    if (_showServerSettings && _serverController.text.trim().isNotEmpty) {
      await ApiConfig.setRuntimeEndpoint(host: _serverController.text.trim());
      if (mounted) {
        setState(() => _endpointLabel = ApiConfig.endpointLabel);
      }
    }
    if (!mounted) return;
    final ok = await auth.login(_emailController.text.trim(), _passwordController.text);
    if (!mounted || ok) return;
    showKemekemToast(
      context,
      title: 'Sign In Failed',
      message: auth.error ?? 'Invalid email or password. Please check your credentials.',
      isError: true,
    );
  }



  void _fillDemo(String email) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = 'password123';
    });
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.only(bottom: bottomInset + 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KDiagonalBrandPanel(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 20, 28, 48),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: KemekemColors.goldBright,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.content_cut_rounded, color: Colors.black, size: 26),
                                ),
                                const Spacer(),
                                Text('v2', style: kemekemLabel(color: KemekemColors.gold.withValues(alpha: 0.6))),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Text('Kemekem', style: kemekemDisplay(context, size: 40)),
                            const SizedBox(height: 6),
                            Text(
                              'Premium grooming,\nbooked in seconds.',
                              style: kemekemDisplay(context, size: 16, color: KemekemColors.textSecondary, weight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(0, -32),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          decoration: BoxDecoration(
                            color: KemekemColors.cardLight,
                            borderRadius: BorderRadius.circular(KemekemRadii.xl),
                            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 40, offset: const Offset(0, 16))],
                          ),
                          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text('Sign in', style: kemekemDisplay(context, size: 24, color: Colors.black)),
                                const SizedBox(height: 4),
                                const Text('Welcome back — enter your credentials.', style: TextStyle(color: Colors.black54, fontSize: 13)),
                                const SizedBox(height: 8),
                                InkWell(
                                  onTap: () => setState(() => _showServerSettings = !_showServerSettings),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 4),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.dns_outlined, size: 15, color: Colors.black45),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            'Server · $_endpointLabel',
                                            style: const TextStyle(color: Colors.black54, fontSize: 12),
                                          ),
                                        ),
                                        Icon(
                                          _showServerSettings ? Icons.expand_less : Icons.expand_more,
                                          size: 18,
                                          color: Colors.black45,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (_showServerSettings) ...[
                                  const SizedBox(height: 8),
                                  TextFormField(
                                    controller: _serverController,
                                    style: const TextStyle(color: Colors.black),
                                    decoration: InputDecoration(
                                      labelText: 'PC IP (port 8090)',
                                      hintText: '10.130.194.194:8090',
                                      helperText: 'Docker API port is 8090.',
                                      labelStyle: const TextStyle(color: Colors.black54),
                                      prefixIcon: const Icon(Icons.lan_outlined, color: Colors.black45),
                                      filled: true,
                                      fillColor: const Color(0xFFF5F5F5),
                                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton(
                                      onPressed: auth.loading ? null : _saveServer,
                                      child: const Text('Save server'),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _emailController,
                                  style: const TextStyle(color: Colors.black),
                                  decoration: InputDecoration(
                                    labelText: 'Email',
                                    labelStyle: const TextStyle(color: Colors.black54),
                                    prefixIcon: const Icon(Icons.mail_outline_rounded, color: Colors.black45),
                                    filled: true,
                                    fillColor: const Color(0xFFF5F5F5),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                  ),
                                  keyboardType: TextInputType.emailAddress,
                                  validator: (v) => v == null || v.isEmpty ? 'Email required' : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _passwordController,
                                  style: const TextStyle(color: Colors.black),
                                  decoration: InputDecoration(
                                    labelText: 'Password',
                                    labelStyle: const TextStyle(color: Colors.black54),
                                    prefixIcon: const Icon(Icons.lock_outline_rounded, color: Colors.black45),
                                    suffixIcon: IconButton(
                                      icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.black45),
                                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                    ),
                                    filled: true,
                                    fillColor: const Color(0xFFF5F5F5),
                                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                  ),
                                  obscureText: _obscurePassword,
                                  validator: (v) => v == null || v.isEmpty ? 'Password required' : null,
                                  onFieldSubmitted: (_) => _submit(),
                                ),
                                const SizedBox(height: 20),
                                SizedBox(
                                  height: 50,
                                  child: ElevatedButton(
                                    onPressed: auth.loading ? null : _submit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.black,
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                                      elevation: 0,
                                    ),
                                    child: auth.loading
                                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                        : const Text('Continue', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton(
                                      onPressed: auth.loading ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RegisterScreen())),
                                      child: const Text('Create account', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 13)),
                                    ),
                                    TextButton(
                                      onPressed: auth.loading ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ForgotPasswordScreen())),
                                      child: const Text('Forgot password?', style: TextStyle(color: Colors.black54, fontSize: 13)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppLocalizations.of(context)?.quickDemoAccess ?? '1-TAP DEMO LOGIN', style: kemekemLabel()),
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 64,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _demoAccounts.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 10),
                              itemBuilder: (_, index) {
                                final acc = _demoAccounts[index];
                                return InkWell(
                                  onTap: auth.loading ? null : () => _fillDemo(acc.$1),
                                  borderRadius: BorderRadius.circular(14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: KemekemColors.surfaceElevated,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: KemekemColors.border),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(acc.$3, color: KemekemColors.goldBright, size: 20),
                                        const SizedBox(width: 8),
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(acc.$2, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white)),
                                            Text(acc.$1.split('@').first, style: const TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
