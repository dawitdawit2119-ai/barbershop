import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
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
import 'core/services/offline_sync_coordinator.dart';
import 'core/theme/kemekem_theme.dart';
import 'l10n/app_localizations.dart';

/// Root navigator so services (deep links, session expiry) can navigate without a widget context.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.loadOverrides();
  final localeState = AppLocaleState();
  await localeState.load();
  final syncCoordinator = OfflineSyncCoordinator();
  final themeController = KemekemThemeController();
  await themeController.load();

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
        ChangeNotifierProvider.value(value: localeState),
        ChangeNotifierProvider.value(value: syncCoordinator),
        ChangeNotifierProvider.value(value: themeController),
      ],
      child: const BarbershopApp(),
    ),
  );
}

class BarbershopApp extends StatefulWidget {
  const BarbershopApp({super.key});

  @override
  State<BarbershopApp> createState() => _BarbershopAppState();
}

class _BarbershopAppState extends State<BarbershopApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // App-level so password-reset / verify-email links work while logged out.
    DeepLinkService.init(rootNavigatorKey);
    context.read<OfflineSyncCoordinator>().start();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    DeepLinkService.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    // Keeps KemekemColors in sync immediately when the OS switches light/dark while the
    // theme mode is "system" — MaterialApp alone only updates Theme.of(context), not the
    // static color getters the rest of the app reads.
    context.read<KemekemThemeController>().updatePlatformBrightness(
          SchedulerBinding.instance.platformDispatcher.platformBrightness,
        );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleState>().locale;
    final themeController = context.watch<KemekemThemeController>();

    return MaterialApp(
      title: 'Kemekem Barbershop',
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: buildKemekemLightTheme(),
      darkTheme: buildKemekemTheme(),
      themeMode: themeController.themeMode,
      // Dismiss the keyboard when tapping outside any text field, app-wide.
      builder: (context, child) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: child,
      ),
      home: Consumer<AuthState>(
        builder: (context, auth, _) {
          if (auth.initializing) {
            return Scaffold(
              body: Center(child: CircularProgressIndicator(color: KemekemColors.goldBright)),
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
  String? _boundUserId;
  String? _boundBranchId;
  String? _boundOrgId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncBranchFromSession());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBranchFromSession();
  }

  void _syncBranchFromSession() {
    final session = context.read<AuthState>().session;
    if (session == null) return;
    if (_boundUserId == session.userId &&
        _boundBranchId == session.branchId &&
        _boundOrgId == session.organizationId) {
      return;
    }
    _boundUserId = session.userId;
    _boundBranchId = session.branchId;
    _boundOrgId = session.organizationId;
    context.read<AppBranchState>().initFromSession(session);
  }

  @override
  void dispose() {
    // A different user may sign in next; never leak the previous branch selection.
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
              Icon(Icons.block, color: KemekemColors.goldBright, size: 48),
              const SizedBox(height: 16),
              Text(
                'The "$role" role uses the web dashboard, not the mobile app.',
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
