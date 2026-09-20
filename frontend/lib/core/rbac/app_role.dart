/// Canonical app roles. Wire from JWT /auth responses — never invent new strings inline.
enum AppRole {
  customer,
  barber,
  receptionist,
  cashier,
  inventoryManager,
  branchManager,
  admin,
  owner,
  superAdmin,
  unknown;

  static AppRole parse(String? raw) {
    switch ((raw ?? '').trim().toUpperCase()) {
      case 'CUSTOMER':
        return AppRole.customer;
      case 'BARBER':
        return AppRole.barber;
      case 'RECEPTIONIST':
        return AppRole.receptionist;
      case 'CASHIER':
        return AppRole.cashier;
      case 'INVENTORY_MANAGER':
        return AppRole.inventoryManager;
      case 'BRANCH_MANAGER':
        return AppRole.branchManager;
      case 'ADMIN':
        return AppRole.admin;
      case 'OWNER':
        return AppRole.owner;
      case 'SUPER_ADMIN':
        return AppRole.superAdmin;
      default:
        return AppRole.unknown;
    }
  }

  String get wireName => switch (this) {
        AppRole.customer => 'CUSTOMER',
        AppRole.barber => 'BARBER',
        AppRole.receptionist => 'RECEPTIONIST',
        AppRole.cashier => 'CASHIER',
        AppRole.inventoryManager => 'INVENTORY_MANAGER',
        AppRole.branchManager => 'BRANCH_MANAGER',
        AppRole.admin => 'ADMIN',
        AppRole.owner => 'OWNER',
        AppRole.superAdmin => 'SUPER_ADMIN',
        AppRole.unknown => 'UNKNOWN',
      };

  String get label => switch (this) {
        AppRole.customer => 'Customer',
        AppRole.barber => 'Barber',
        AppRole.receptionist => 'Reception',
        AppRole.cashier => 'Cashier',
        AppRole.inventoryManager => 'Inventory',
        AppRole.branchManager => 'Branch manager',
        AppRole.admin => 'Admin',
        AppRole.owner => 'Owner',
        AppRole.superAdmin => 'Platform',
        AppRole.unknown => 'Unknown',
      };

  /// Which product shell this role enters after login.
  AppShellKind get shell => switch (this) {
        AppRole.customer => AppShellKind.customer,
        AppRole.barber => AppShellKind.barber,
        AppRole.superAdmin => AppShellKind.platform,
        AppRole.receptionist ||
        AppRole.cashier ||
        AppRole.inventoryManager ||
        AppRole.branchManager ||
        AppRole.admin ||
        AppRole.owner =>
          AppShellKind.ops,
        AppRole.unknown => AppShellKind.none,
      };

  bool get isStaffOps => shell == AppShellKind.ops;
  bool get isSupported => shell != AppShellKind.none;
}

enum AppShellKind { customer, barber, ops, platform, none }
