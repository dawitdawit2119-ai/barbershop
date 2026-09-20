import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/auth_session.dart';
import '../rbac/rbac.dart';
import '../services/auth_state.dart';

/// Hides [child] unless the signed-in session can access [module] or [permission].
class PermissionGate extends StatelessWidget {
  final AdminModule? module;
  final String? permission;
  final Widget child;
  final Widget? fallback;

  const PermissionGate({
    super.key,
    this.module,
    this.permission,
    required this.child,
    this.fallback,
  }) : assert(module != null || permission != null);

  static bool allow(AuthSession? session, {AdminModule? module, String? permission}) {
    if (session == null) return false;
    final access = session.access;
    if (permission != null && !access.can(permission)) return false;
    if (module != null && !access.canAccessModule(module)) return false;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AuthState>().session;
    final ok = allow(session, module: module, permission: permission);
    if (ok) return child;
    return fallback ?? const SizedBox.shrink();
  }
}
