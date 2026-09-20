import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/services/app_locale_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_layouts.dart';
import '../../l10n/app_localizations.dart';
import 'email_verify_screen.dart';
import 'sessions_screen.dart';

/// Account security & preference shortcuts shared across customer and staff shells.
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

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
                    child: const Icon(Icons.person, color: KemekemColors.goldBright),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(session.email, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        Text('Role: ${session.appRole.label}', style: const TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          KBentoTile(
            onTap: () => context.read<AppLocaleState>().toggleLocale(),
            padding: const EdgeInsets.all(16),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.language_rounded, color: KemekemColors.goldBright),
              title: const Text('Language / ቋንቋ'),
              subtitle: Text(localeState.isAmharic ? 'አማርኛ (Amharic) • Tap for English' : 'English • መታ ያድርጉ ለ አማርኛ'),
              trailing: Text(
                localeState.isAmharic ? 'EN' : 'አማ',
                style: const TextStyle(fontWeight: FontWeight.bold, color: KemekemColors.goldBright, fontSize: 16),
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
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.devices_other_rounded, color: KemekemColors.goldBright),
              title: Text('Active sessions'),
              subtitle: Text('See devices signed in to your account'),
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
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.mark_email_read_outlined, color: KemekemColors.goldBright),
              title: Text('Verify email'),
              subtitle: Text('Confirm your email with a verification token'),
              trailing: Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
            ),
          ),
          const SizedBox(height: 24),
          KBentoTile(
            light: true,
            onTap: () {
              Navigator.pop(context);
              context.read<AuthState>().logout();
            },
            padding: const EdgeInsets.all(16),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout_rounded, color: KemekemColors.error),
              title: Text(l10n.signOut, style: const TextStyle(color: KemekemColors.error, fontWeight: FontWeight.bold)),
              subtitle: const Text('Sign out of your session on this device', style: TextStyle(color: Colors.black54)),
            ),
          ),
        ],
      ),
    );
  }
}
