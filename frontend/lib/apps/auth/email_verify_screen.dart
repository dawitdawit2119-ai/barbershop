import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/api/auth_api.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/customer_profile_state.dart';
import '../../core/theme/kemekem_theme.dart';

class EmailVerifyScreen extends StatefulWidget {
  final String? initialToken;

  const EmailVerifyScreen({super.key, this.initialToken});

  @override
  State<EmailVerifyScreen> createState() => _EmailVerifyScreenState();
}

class _EmailVerifyScreenState extends State<EmailVerifyScreen> {
  final _tokenController = TextEditingController();
  bool _loading = false;
  String? _message;
  int _cooldownSeconds = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    if (widget.initialToken != null) {
      _tokenController.text = widget.initialToken!;
      _verify();
    }
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _tokenController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    setState(() => _cooldownSeconds = 60);
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_cooldownSeconds <= 1) {
        t.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds--);
      }
    });
  }

  Future<void> _verify() async {
    final token = _tokenController.text.trim();
    if (token.isEmpty) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    final result = await AuthApi.verifyEmail(token);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _message = result.isSuccess ? 'Email verified successfully.' : (result.error ?? 'Verification failed');
    });

    if (result.isSuccess) {
      final session = context.read<AuthState>().session;
      if (session != null) {
        context.read<CustomerProfileState>().loadForSession(session);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(title: const Text('Verify Email')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter the verification token sent to your registered email address.',
              style: TextStyle(color: KemekemColors.textSecondary),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _tokenController,
              decoration: const InputDecoration(
                labelText: 'Verification Token',
                prefixIcon: Icon(Icons.mark_email_read_outlined),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: KemekemColors.gold,
                foregroundColor: Colors.black,
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: _loading ? null : _verify,
              child: _loading
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black))
                  : const Text('Verify', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _cooldownSeconds > 0 ? null : _startCooldown,
              child: Text(
                _cooldownSeconds > 0 ? 'Resend code in ${_cooldownSeconds}s' : 'Resend verification code',
              ),
            ),
            if (_message != null) ...[
              const SizedBox(height: 16),
              Text(
                _message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _message!.toLowerCase().contains('success') ? Colors.greenAccent : Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
