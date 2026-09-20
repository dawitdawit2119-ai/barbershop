import '../rbac/permission_codes.dart';

/// Keep in sync with admin-web/src/lib/permissions.ts
/// Prefer [ModulePermissions] / [AccessPolicy] for new code.
class AdminModulePermissions {
  static List<String> get overview => ModulePermissions.of(AdminModule.overview);
  static List<String> get chairs => ModulePermissions.of(AdminModule.chairs);
  static List<String> get finance => ModulePermissions.of(AdminModule.finance);
  static List<String> get live => ModulePermissions.of(AdminModule.live);
  static List<String> get payments => ModulePermissions.of(AdminModule.payments);
  static List<String> get verifier => ModulePermissions.of(AdminModule.verifier);
  static List<String> get inventory => ModulePermissions.of(AdminModule.inventory);
  static List<String> get economics => ModulePermissions.of(AdminModule.economics);
  static List<String> get crm => ModulePermissions.of(AdminModule.crm);
  static List<String> get manage => ModulePermissions.of(AdminModule.manage);
  static List<String> get branches => ModulePermissions.of(AdminModule.branches);
  static List<String> get settings => ModulePermissions.of(AdminModule.settings);
  static List<String> get availability => ModulePermissions.of(AdminModule.availability);
  static List<String> get notifications => ModulePermissions.of(AdminModule.notifications);
  static List<String> get procurement => ModulePermissions.of(AdminModule.procurement);
  static List<String> get reviews => ModulePermissions.of(AdminModule.reviews);
  static List<String> get users => ModulePermissions.of(AdminModule.users);
  static List<String> get roles => ModulePermissions.of(AdminModule.roles);
  static List<String> get audit => ModulePermissions.of(AdminModule.audit);
  static List<String> get billing => ModulePermissions.of(AdminModule.billing);
  static List<String> get ai => ModulePermissions.of(AdminModule.ai);
  static List<String> get frontDesk => ModulePermissions.of(AdminModule.frontDesk);
  static List<String> get pos => ModulePermissions.of(AdminModule.pos);
  static List<String> get demand => ModulePermissions.of(AdminModule.demand);
  static List<String> get marketing => ModulePermissions.of(AdminModule.marketing);
  static List<String> get pricing => ModulePermissions.of(AdminModule.pricing);
  static List<String> get payroll => ModulePermissions.of(AdminModule.payroll);
}
