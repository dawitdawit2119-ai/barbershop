import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/app_locale_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_confirm_dialog.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/theme_mode_tile.dart';
import '../../l10n/app_localizations.dart';
import 'email_verify_screen.dart';
import 'sessions_screen.dart';

/// Account security & preference shortcuts shared across customer and staff shells.
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showKConfirmDialog(
      context,
      title: 'Sign out?',
      message: 'You will be signed out on this device. Any unsynced offline changes are kept until you sign in again.',
      confirmLabel: 'Sign out',
      destructive: true,
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !context.mounted) return;
    Navigator.pop(context);
    await context.read<AuthState>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final localeState = context.watch<AppLocaleState>();
    final l10n = AppLocalizations.of(context)!;
    final session = context.watch<AuthState>().session;

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Account & settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (session != null) ...[
            KBentoTile(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: KemekemColors.goldBright.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(Icons.person, color: KemekemColors.goldBright),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(session.email, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        Text('Role: ${session.appRole.label}',
                            style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          const ThemeModeTile(),
          const SizedBox(height: 12),
          KBentoTile(
            onTap: () => context.read<AppLocaleState>().toggleLocale(),
            padding: const EdgeInsets.all(16),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.language_rounded, color: KemekemColors.goldBright),
              title: const Text('Language / ቋንቋ'),
              subtitle: Text(localeState.isAmharic ? 'አማርኛ (Amharic) • Tap for English' : 'English • መታ ያድርጉ ለ አማርኛ'),
              trailing: Text(
                localeState.isAmharic ? 'EN' : 'አማ',
                style: TextStyle(fontWeight: FontWeight.bold, color: KemekemColors.goldBright, fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 12),
          KBentoTile(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SessionsScreen()),
            ),
            padding: const EdgeInsets.all(16),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.devices_other_rounded, color: KemekemColors.goldBright),
              title: const Text('Active sessions'),
              subtitle: const Text('See devices signed in to your account'),
              trailing: Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
            ),
          ),
          const SizedBox(height: 12),
          KBentoTile(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EmailVerifyScreen()),
            ),
            padding: const EdgeInsets.all(16),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.mark_email_read_outlined, color: KemekemColors.goldBright),
              title: const Text('Verify email'),
              subtitle: const Text('Confirm your email with a verification token'),
              trailing: Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
            ),
          ),
          const SizedBox(height: 24),
          KBentoTile(
            light: true,
            onTap: () => _confirmSignOut(context),
            padding: const EdgeInsets.all(16),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.logout_rounded, color: KemekemColors.error),
              title: Text(l10n.signOut, style: TextStyle(color: KemekemColors.error, fontWeight: FontWeight.bold)),
              subtitle: const Text('Sign out of your session on this device', style: TextStyle(color: Colors.black54)),
            ),
          ),
        ],
      ),
    );
  }
}
