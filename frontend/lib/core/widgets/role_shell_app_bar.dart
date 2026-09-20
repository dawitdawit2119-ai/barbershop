import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../services/app_locale_state.dart';
import '../services/auth_state.dart';
import '../theme/kemekem_theme.dart';
import '../../apps/auth/account_settings_screen.dart';

/// Top actions for single-role shells (customer, barber) — logout + locale.
class RoleShellAppBar extends StatelessWidget implements PreferredSizeWidget {
  const RoleShellAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final localeState = context.watch<AppLocaleState>();
    final session = context.watch<AuthState>().session;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        child: Row(
          children: [
            if (session != null)
              Expanded(
                child: Text(
                  session.appRole.label,
                  style: kemekemLabel(color: KemekemColors.textMuted),
                ),
              ),
            IconButton(
              icon: const Icon(Icons.settings_outlined, color: KemekemColors.textMuted, size: 22),
              tooltip: 'Account settings',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountSettingsScreen())),
            ),
            IconButton(
              icon: Text(
                localeState.isAmharic ? 'EN' : 'አማ',
                style: const TextStyle(fontWeight: FontWeight.bold, color: KemekemColors.goldBright),
              ),
              tooltip: l10n.languageToggle,
              onPressed: () => context.read<AppLocaleState>().toggleLocale(),
            ),
            IconButton(
              icon: const Icon(Icons.logout_rounded, color: KemekemColors.textMuted, size: 22),
              tooltip: l10n.signOut,
              onPressed: () => context.read<AuthState>().logout(),
            ),
          ],
        ),
      ),
    );
  }
}
