import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/services/auth_state.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  int _role = 0; // 0 = customer, 1 = shop
  bool _obscurePassword = true;

  final _orgNameController = TextEditingController();
  final _branchNameController = TextEditingController();
  final _areaController = TextEditingController(text: 'Bole');

  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController(text: '+2519');
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  static final _emailRegex = RegExp(r'^[^@]+@[^@]+\.[^@]+');

  @override
  void dispose() {
    _orgNameController.dispose();
    _branchNameController.dispose();
    _areaController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthState auth) async {
    if (!_formKey.currentState!.validate()) return;
    final ok = _role == 1
        ? await auth.registerShop(
            organizationName: _orgNameController.text.trim(),
            branchName: _branchNameController.text.trim(),
            area: _areaController.text.trim(),
            ownerEmail: _emailController.text.trim(),
            ownerPassword: _passwordController.text,
          )
        : await auth.registerCustomer(
            fullName: _fullNameController.text.trim(),
            phone: _phoneController.text.trim(),
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    if (!mounted) return;
    if (!ok) {
      showKemekemToast(
        context,
        title: 'Registration Error',
        message: auth.error ?? 'Could not create your account. Phone or email may already be registered.',
        isError: true,
      );
    } else {
      showKemekemToast(
        context,
        title: 'Account Created',
        message: 'Welcome to Kemekem! Your account has been registered successfully.',
        isError: false,
      );
      Navigator.pop(context);
    }
  }


  InputDecoration _field(String label, {IconData? icon, Widget? suffixIcon}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.black54),
      prefixIcon: icon != null ? Icon(icon, color: Colors.black45, size: 20) : null,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF5F5F5),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Join Kemekem', style: kemekemDisplay(context, size: 20)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text('Who are you?', style: kemekemDisplay(context, size: 28)),
            const SizedBox(height: 6),
            const Text('Pick a role — each has a tailored experience.', style: TextStyle(color: KemekemColors.textSecondary)),
            const SizedBox(height: 20),
            KRoleSelectCard(
              title: 'Customer',
              subtitle: 'Book cuts, join queues, earn loyalty',
              icon: Icons.person_outline_rounded,
              selected: _role == 0,
              onTap: () => setState(() => _role = 0),
            ),
            const SizedBox(height: 12),
            KRoleSelectCard(
              title: 'Shop Owner',
              subtitle: 'Register your barbershop & branch',
              icon: Icons.storefront_rounded,
              selected: _role == 1,
              onTap: () => setState(() => _role = 1),
            ),
            const SizedBox(height: 28),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              child: _role == 1 ? _shopFields() : _customerFields(),
            ),
            const SizedBox(height: 24),
            KPrimaryButton(
              label: auth.loading ? 'Creating account…' : (_role == 1 ? 'Register shop' : 'Create account'),
              loading: auth.loading,
              onPressed: () => _submit(auth),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shopFields() {
    return Column(
      key: const ValueKey('shop'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Shop details', style: kemekemLabel(color: KemekemColors.goldBright)),
        const SizedBox(height: 14),
        KBentoTile(
          light: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              TextFormField(
                controller: _orgNameController,
                style: const TextStyle(color: Colors.black),
                decoration: _field('Organization name', icon: Icons.business_rounded),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _branchNameController,
                style: const TextStyle(color: Colors.black),
                decoration: _field('Branch name', icon: Icons.location_city_rounded),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _areaController,
                style: const TextStyle(color: Colors.black),
                decoration: _field('Area', icon: Icons.map_outlined),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                style: const TextStyle(color: Colors.black),
                decoration: _field('Owner email', icon: Icons.mail_outline_rounded),
                keyboardType: TextInputType.emailAddress,
                validator: (v) => v == null || !_emailRegex.hasMatch(v.trim()) ? 'Valid email required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                style: const TextStyle(color: Colors.black),
                obscureText: _obscurePassword,
                decoration: _field(
                  'Password',
                  icon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.black45),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (v) => v == null || v.length < 6 ? 'Min 6 characters' : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _customerFields() {
    return Column(
      key: const ValueKey('customer'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Your profile', style: kemekemLabel(color: KemekemColors.goldBright)),
        const SizedBox(height: 14),
        KBentoTile(
          light: true,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              TextFormField(
                controller: _fullNameController,
                style: const TextStyle(color: Colors.black),
                decoration: _field('Full name', icon: Icons.badge_outlined),
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                style: const TextStyle(color: Colors.black),
                decoration: _field('Phone', icon: Icons.phone_outlined),
                keyboardType: TextInputType.phone,
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                style: const TextStyle(color: Colors.black),
                decoration: _field('Email', icon: Icons.mail_outline_rounded),
                keyboardType: TextInputType.emailAddress,
                validator: (v) => v == null || !_emailRegex.hasMatch(v.trim()) ? 'Valid email required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                style: const TextStyle(color: Colors.black),
                obscureText: _obscurePassword,
                decoration: _field(
                  'Password',
                  icon: Icons.lock_outline_rounded,
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Colors.black45),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (v) => v == null || v.length < 6 ? 'Min 6 characters' : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
