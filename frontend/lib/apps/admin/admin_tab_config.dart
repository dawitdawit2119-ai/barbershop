import '../../core/models/auth_session.dart';
import '../../core/rbac/rbac.dart';

enum AdminTabKind {
  overview,
  frontDesk,
  pos,
  payments,
  verifier,
  liveShop,
  inventory,
  economics,
  finance,
  chairs,
  manage,
  branches,
  settings,
  availability,
  crm,
  notifications,
  procurement,
  reviews,
  users,
  roles,
  audit,
  billing,
  ai,
  payroll,
  demand,
  marketing,
  pricing,
}

extension AdminTabKindWire on AdminTabKind {
  String get wireName => name;
}

class AdminTabDef {
  final String label;
  final AdminTabKind kind;
  final AdminModule module;
  final bool Function(AccessPolicy access)? extraVisible;

  const AdminTabDef({
    required this.label,
    required this.kind,
    required this.module,
    this.extraVisible,
  });

  bool isVisible(AuthSession session) {
    final access = session.access;
    if (extraVisible != null) {
      return extraVisible!(access);
    }
    return access.canAccessModule(module);
  }
}

/// Permission-driven ops modules. Fail closed when permissions are empty.
const allAdminTabs = [
  AdminTabDef(label: 'Overview', kind: AdminTabKind.overview, module: AdminModule.overview),
  AdminTabDef(
    label: 'Front Desk',
    kind: AdminTabKind.frontDesk,
    module: AdminModule.frontDesk,
    extraVisible: _frontDeskVisible,
  ),
  AdminTabDef(label: 'POS', kind: AdminTabKind.pos, module: AdminModule.pos),
  AdminTabDef(
    label: 'Payments',
    kind: AdminTabKind.payments,
    module: AdminModule.payments,
    extraVisible: _paymentsVisible,
  ),
  AdminTabDef(label: 'Verifier', kind: AdminTabKind.verifier, module: AdminModule.verifier),
  AdminTabDef(label: 'Live Shop', kind: AdminTabKind.liveShop, module: AdminModule.live),
  AdminTabDef(label: 'Inventory', kind: AdminTabKind.inventory, module: AdminModule.inventory),
  AdminTabDef(label: 'Economics', kind: AdminTabKind.economics, module: AdminModule.economics),
  AdminTabDef(label: 'Finance', kind: AdminTabKind.finance, module: AdminModule.finance),
  AdminTabDef(label: 'Chairs', kind: AdminTabKind.chairs, module: AdminModule.chairs),
  AdminTabDef(label: 'Manage', kind: AdminTabKind.manage, module: AdminModule.manage),
  AdminTabDef(label: 'Branches', kind: AdminTabKind.branches, module: AdminModule.branches),
  AdminTabDef(label: 'Settings', kind: AdminTabKind.settings, module: AdminModule.settings),
  AdminTabDef(label: 'Availability', kind: AdminTabKind.availability, module: AdminModule.availability),
  AdminTabDef(label: 'CRM', kind: AdminTabKind.crm, module: AdminModule.crm),
  AdminTabDef(label: 'Notifications', kind: AdminTabKind.notifications, module: AdminModule.notifications),
  AdminTabDef(label: 'Procurement', kind: AdminTabKind.procurement, module: AdminModule.procurement),
  AdminTabDef(label: 'Reviews', kind: AdminTabKind.reviews, module: AdminModule.reviews),
  AdminTabDef(label: 'Users', kind: AdminTabKind.users, module: AdminModule.users),
  AdminTabDef(label: 'Roles', kind: AdminTabKind.roles, module: AdminModule.roles),
  AdminTabDef(label: 'Audit', kind: AdminTabKind.audit, module: AdminModule.audit),
  AdminTabDef(label: 'Billing', kind: AdminTabKind.billing, module: AdminModule.billing),
  AdminTabDef(label: 'Payroll', kind: AdminTabKind.payroll, module: AdminModule.payroll),
  AdminTabDef(label: 'Demand', kind: AdminTabKind.demand, module: AdminModule.demand),
  AdminTabDef(label: 'Marketing', kind: AdminTabKind.marketing, module: AdminModule.marketing),
  AdminTabDef(label: 'Pricing', kind: AdminTabKind.pricing, module: AdminModule.pricing),
  AdminTabDef(label: 'AI', kind: AdminTabKind.ai, module: AdminModule.ai),
];

bool _frontDeskVisible(AccessPolicy access) =>
    access.canManageQueue || access.canAccessModule(AdminModule.frontDesk);

bool _paymentsVisible(AccessPolicy access) =>
    access.canAccessModule(AdminModule.payments) || access.canVerifyPayments;

List<AdminTabDef> visibleAdminTabs(AuthSession session) {
  return allAdminTabs.where((tab) => tab.isVisible(session)).toList();
}

int defaultAdminTabIndex(AuthSession session, List<AdminTabDef> tabs) {
  final landing = session.access.defaultOpsLandingTab;
  if (landing == null) return 0;
  final idx = tabs.indexWhere((tab) => tab.kind.wireName == landing);
  return idx >= 0 ? idx : 0;
}
