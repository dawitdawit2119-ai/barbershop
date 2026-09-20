/// ERP permission catalog codes used by Flutter.
/// Keep module matrices in sync with admin-web/src/lib/permissions.ts
abstract final class PermissionCodes {
  static const dashboardView = 'dashboard.view';
  static const financeView = 'finance.view';
  static const expensesView = 'expenses.view';
  static const expensesManage = 'expenses.manage';
  static const chairsView = 'chairs.view';
  static const chairsManage = 'chairs.manage';
  static const liveView = 'live.view';
  static const queueView = 'queue.view';
  static const queueManage = 'queue.manage';
  static const paymentsView = 'payments.view';
  static const paymentsVerify = 'payments.verify';
  static const paymentsRefund = 'payments.refund';
  static const inventoryView = 'inventory.view';
  static const inventoryManage = 'inventory.manage';
  static const staffView = 'staff.view';
  static const crmView = 'crm.view';
  static const servicesView = 'services.view';
  static const servicesManage = 'services.manage';
  static const barbersManage = 'barbers.manage';
  static const branchesView = 'branches.view';
  static const branchesManage = 'branches.manage';
  static const settingsManage = 'settings.manage';
  static const notificationsView = 'notifications.view';
  static const notificationsSend = 'notifications.send';
  static const procurementView = 'procurement.view';
  static const procurementManage = 'procurement.manage';
  static const reviewsView = 'reviews.view';
  static const reviewsModerate = 'reviews.moderate';
  static const reviewsRespond = 'reviews.respond';
  static const usersView = 'users.view';
  static const usersManage = 'users.manage';
  static const rolesView = 'roles.view';
  static const rolesManage = 'roles.manage';
  static const auditView = 'audit.view';
  static const billingView = 'billing.view';
  static const billingManage = 'billing.manage';
  static const posCheckout = 'pos.checkout';
  static const posDrawer = 'pos.drawer';
  static const demandView = 'demand.view';
  static const marketingView = 'marketing.view';
  static const marketingManage = 'marketing.manage';
  static const pricingView = 'pricing.view';
  static const pricingManage = 'pricing.manage';
}

/// Module → any-of permission matrix (aligned with admin-web).
enum AdminModule {
  overview,
  chairs,
  finance,
  live,
  payments,
  verifier,
  inventory,
  economics,
  payroll,
  crm,
  manage,
  branches,
  settings,
  availability,
  notifications,
  procurement,
  reviews,
  users,
  roles,
  audit,
  billing,
  ai,
  frontDesk,
  pos,
  demand,
  marketing,
  pricing,
}

abstract final class ModulePermissions {
  static const Map<AdminModule, List<String>> matrix = {
    AdminModule.overview: [PermissionCodes.dashboardView, PermissionCodes.financeView],
    AdminModule.chairs: [
      PermissionCodes.chairsView,
      PermissionCodes.chairsManage,
      PermissionCodes.liveView,
    ],
    AdminModule.finance: [PermissionCodes.financeView, PermissionCodes.expensesView],
    AdminModule.live: [PermissionCodes.liveView, PermissionCodes.queueView],
    AdminModule.payments: [PermissionCodes.paymentsView],
    AdminModule.verifier: [PermissionCodes.paymentsVerify],
    AdminModule.inventory: [PermissionCodes.inventoryView],
    AdminModule.economics: [PermissionCodes.staffView, PermissionCodes.financeView],
    AdminModule.payroll: [PermissionCodes.staffView, PermissionCodes.financeView],
    AdminModule.crm: [PermissionCodes.crmView],
    AdminModule.manage: [
      PermissionCodes.servicesManage,
      PermissionCodes.barbersManage,
      PermissionCodes.branchesManage,
    ],
    AdminModule.branches: [PermissionCodes.branchesView, PermissionCodes.branchesManage],
    AdminModule.settings: [PermissionCodes.settingsManage],
    AdminModule.availability: [PermissionCodes.servicesManage],
    AdminModule.notifications: [PermissionCodes.notificationsView],
    AdminModule.procurement: [PermissionCodes.procurementView, PermissionCodes.procurementManage],
    AdminModule.reviews: [
      PermissionCodes.reviewsView,
      PermissionCodes.reviewsModerate,
      PermissionCodes.reviewsRespond,
    ],
    AdminModule.users: [PermissionCodes.usersView],
    AdminModule.roles: [PermissionCodes.rolesView],
    AdminModule.audit: [PermissionCodes.auditView],
    AdminModule.billing: [PermissionCodes.billingView, PermissionCodes.billingManage],
    AdminModule.ai: [PermissionCodes.financeView, PermissionCodes.dashboardView],
    AdminModule.frontDesk: [
      PermissionCodes.queueManage,
      PermissionCodes.liveView,
      PermissionCodes.queueView,
    ],
    AdminModule.pos: [
      PermissionCodes.posCheckout,
      PermissionCodes.posDrawer,
      PermissionCodes.paymentsView,
      PermissionCodes.queueManage,
    ],
    AdminModule.demand: [PermissionCodes.demandView, PermissionCodes.financeView],
    AdminModule.marketing: [PermissionCodes.marketingView],
    AdminModule.pricing: [PermissionCodes.pricingView],
  };

  static List<String> of(AdminModule module) => matrix[module] ?? const [];
}
