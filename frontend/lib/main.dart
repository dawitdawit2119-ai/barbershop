import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'apps/auth/login_screen.dart';
import 'apps/platform/platform_console_screen.dart';
import 'core/services/deep_link_service.dart';
import 'apps/customer/customer_home_screen.dart';
import 'apps/barber/barber_home_screen.dart';
import 'apps/admin/admin_dashboard_screen.dart';
import 'core/config/api_config.dart';
import 'core/models/auth_session.dart';
import 'core/rbac/rbac.dart';
import 'core/services/app_branch_state.dart';
import 'core/services/app_locale_state.dart';
import 'core/services/auth_state.dart';
import 'core/services/customer_profile_state.dart';
import 'core/theme/kemekem_theme.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.loadOverrides();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CustomerProfileState()),
        ChangeNotifierProvider(
          create: (context) {
            final auth = AuthState();
            auth.attachProfileState(context.read<CustomerProfileState>());
            auth.restoreSession();
            return auth;
          },
        ),
        ChangeNotifierProvider(create: (_) => AppBranchState()),
        ChangeNotifierProvider(create: (_) => AppLocaleState()),
      ],
      child: const BarbershopApp(),
    ),
  );
}

class BarbershopApp extends StatelessWidget {
  const BarbershopApp({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleState>().locale;

    return MaterialApp(
      title: 'Barbershop OS',
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildKemekemTheme(),
      home: Consumer<AuthState>(
        builder: (context, auth, _) {
          if (auth.initializing) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator(color: Colors.amber)),
            );
          }
          if (!auth.isAuthenticated) {
            return const LoginScreen();
          }
          return RoleGate(session: auth.session!);
        },
      ),
    );
  }
}

/// Routes an authenticated session into exactly one product shell.
class RoleGate extends StatelessWidget {
  final AuthSession session;

  const RoleGate({super.key, required this.session});

  @override
  Widget build(BuildContext context) {
    switch (session.appRole.shell) {
      case AppShellKind.platform:
        return const PlatformConsoleScreen();
      case AppShellKind.customer:
        return const _RoleShell(child: CustomerHomeScreen());
      case AppShellKind.barber:
        return const _RoleShell(child: BarberHomeScreen());
      case AppShellKind.ops:
        return const _RoleShell(child: AdminDashboardScreen());
      case AppShellKind.none:
        return _UnsupportedRoleScreen(role: session.role);
    }
  }
}

class _RoleShell extends StatefulWidget {
  final Widget child;

  const _RoleShell({required this.child});

  @override
  State<_RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<_RoleShell> {
  String? _boundBranchId;
  String? _boundOrgId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncBranchFromSession();
      DeepLinkService.init(context);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBranchFromSession();
  }

  void _syncBranchFromSession() {
    final session = context.read<AuthState>().session;
    if (session == null) return;
    if (_boundBranchId == session.branchId && _boundOrgId == session.organizationId) {
      return;
    }
    _boundBranchId = session.branchId;
    _boundOrgId = session.organizationId;
    context.read<AppBranchState>().initFromSession(session);
  }

  @override
  void dispose() {
    DeepLinkService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KemekemColors.bg,
      body: widget.child,
    );
  }
}

class _UnsupportedRoleScreen extends StatelessWidget {
  final String role;

  const _UnsupportedRoleScreen({required this.role});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.block, color: Colors.amber, size: 48),
              const SizedBox(height: 16),
              Text(
                'Role "$role" is not supported in the mobile app.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => context.read<AuthState>().logout(),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
