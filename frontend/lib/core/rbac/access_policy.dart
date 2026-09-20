import '../models/auth_session.dart';
import 'app_role.dart';
import 'permission_codes.dart';

/// Single policy surface for shell routing, module visibility, and actions.
///
/// Module/action gates trust the permission list from `/auth/me`.
/// Role is used only for product shell selection and UX defaults — not for
/// unlocking ops modules (OWNER/ADMIN already receive full permission sets).
class AccessPolicy {
  final AuthSession session;

  const AccessPolicy(this.session);

  AppRole get role => session.appRole;

  AppShellKind get shell => role.shell;

  bool get isSupported => role.isSupported;

  bool can(String permission) => session.hasPermission(permission);

  bool canAny(Iterable<String> permissions) =>
      permissions.any(session.hasPermission);

  bool canAll(Iterable<String> permissions) =>
      permissions.every(session.hasPermission);

  bool canAccessModule(AdminModule module) =>
      canAny(ModulePermissions.of(module));

  // ── Action-level capabilities ──────────────────────────────────────────

  bool get canManageQueue => can(PermissionCodes.queueManage);

  bool get canVerifyPayments => can(PermissionCodes.paymentsVerify);

  /// Backend `/payment/{id}/refund` is still role-gated; prefer permission when present.
  bool get canRefundPayments {
    if (can(PermissionCodes.paymentsRefund)) return true;
    return switch (role) {
      AppRole.owner ||
      AppRole.admin ||
      AppRole.receptionist ||
      AppRole.branchManager =>
        true,
      _ => false,
    };
  }

  bool get canManageChairs => can(PermissionCodes.chairsManage);

  bool get canManageInventory => can(PermissionCodes.inventoryManage);

  bool get canManageProcurement => can(PermissionCodes.procurementManage);

  bool get canModerateReviews => can(PermissionCodes.reviewsModerate);

  bool get canRespondReviews => can(PermissionCodes.reviewsRespond);

  bool get canManageUsers => can(PermissionCodes.usersManage);

  bool get canManageRoles => can(PermissionCodes.rolesManage);

  bool get canManageBranches => can(PermissionCodes.branchesManage);

  bool get canManageFinance =>
      can(PermissionCodes.expensesManage) || can(PermissionCodes.financeView);

  bool get canSendNotifications => can(PermissionCodes.notificationsSend);

  bool get canManageMarketing => can(PermissionCodes.marketingManage);

  bool get canManagePricing => can(PermissionCodes.pricingManage);

  bool get canOperateFrontDesk =>
      can(PermissionCodes.queueManage) || canAccessModule(AdminModule.frontDesk);

  /// Preferred landing tab kind name for ops roles (matches [AdminTabKind] names).
  String? get defaultOpsLandingTab {
    return switch (role) {
      AppRole.cashier => 'pos',
      AppRole.receptionist => 'frontDesk',
      AppRole.inventoryManager => 'inventory',
      AppRole.branchManager => 'overview',
      _ => null,
    };
  }
}

extension AuthSessionAccess on AuthSession {
  AccessPolicy get access => AccessPolicy(this);
}
