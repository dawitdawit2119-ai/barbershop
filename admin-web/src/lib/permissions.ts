/**
 * Shared admin module → permission any-of matrix.
 * Keep in sync with frontend/lib/core/config/admin_permissions.dart
 */
export const MODULE_PERMISSIONS = {
  overview: ['dashboard.view', 'finance.view'],
  branches: ['branches.view', 'branches.manage'],
  users: ['users.view'],
  roles: ['roles.view'],
  live: ['live.view', 'queue.view'],
  chairs: ['chairs.view', 'chairs.manage', 'live.view'],
  payments: ['payments.view'],
  verifier: ['payments.verify'],
  catalog: ['services.view', 'services.manage', 'barbers.manage'],
  availability: ['services.manage'],
  crm: ['crm.view'],
  finance: ['finance.view', 'expenses.view'],
  demand: ['demand.view', 'finance.view'],
  ai: ['finance.view', 'dashboard.view'],
  inventory: ['inventory.view'],
  staff: ['staff.view', 'finance.view'],
  procurement: ['procurement.view', 'procurement.manage'],
  settings: ['settings.manage'],
  billing: ['billing.view', 'billing.manage'],
  marketing: ['marketing.view'],
  pricing: ['pricing.view'],
  notifications: ['notifications.view'],
  reviews: ['reviews.view', 'reviews.moderate', 'reviews.respond'],
  audit: ['audit.view'],
  frontDesk: ['queue.manage', 'live.view', 'queue.view'],
  pos: ['pos.checkout', 'pos.drawer', 'payments.view', 'queue.manage'],
  payroll: ['staff.view', 'finance.view'],
} as const;

export type ModuleKey = keyof typeof MODULE_PERMISSIONS;

export function hasAnyPermission(
  permissions: Set<string> | string[] | undefined,
  required: readonly string[],
): boolean {
  if (!permissions) return false;
  const allowed = permissions instanceof Set ? permissions : new Set(permissions);
  return required.some((code) => allowed.has(code));
}

export function canAccessModule(
  permissions: Set<string> | string[] | undefined,
  module: ModuleKey,
): boolean {
  return hasAnyPermission(permissions, MODULE_PERMISSIONS[module]);
}
