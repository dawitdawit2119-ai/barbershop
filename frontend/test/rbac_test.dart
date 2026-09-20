import 'package:flutter_test/flutter_test.dart';
import 'package:barbershop_app/core/models/auth_session.dart';
import 'package:barbershop_app/core/rbac/rbac.dart';
import 'package:barbershop_app/apps/admin/admin_tab_config.dart';

AuthSession _session({
  required String role,
  List<String> permissions = const [],
}) {
  return AuthSession(
    token: 't',
    userId: 'u1',
    email: 'a@b.c',
    role: role,
    permissions: permissions,
  );
}

void main() {
  group('AppRole', () {
    test('maps roles to shells', () {
      expect(AppRole.parse('CUSTOMER').shell, AppShellKind.customer);
      expect(AppRole.parse('BARBER').shell, AppShellKind.barber);
      expect(AppRole.parse('CASHIER').shell, AppShellKind.ops);
      expect(AppRole.parse('OWNER').shell, AppShellKind.ops);
      expect(AppRole.parse('SUPER_ADMIN').shell, AppShellKind.platform);
      expect(AppRole.parse('WEIRD').shell, AppShellKind.none);
    });
  });

  group('AccessPolicy', () {
    test('module access is permission-driven, not role-bypass', () {
      final cashier = _session(
        role: 'CASHIER',
        permissions: ['pos.checkout', 'payments.view', 'queue.manage'],
      );
      expect(cashier.access.canAccessModule(AdminModule.pos), isTrue);
      expect(cashier.access.canAccessModule(AdminModule.billing), isFalse);
      expect(cashier.access.canAccessModule(AdminModule.inventory), isFalse);
    });

    test('OWNER without permissions does not unlock modules via role alone', () {
      final owner = _session(role: 'OWNER', permissions: const []);
      expect(owner.access.canAccessModule(AdminModule.overview), isFalse);
      expect(visibleAdminTabs(owner), isEmpty);
    });

    test('OWNER with permissions sees matching modules', () {
      final owner = _session(
        role: 'OWNER',
        permissions: ['dashboard.view', 'finance.view', 'inventory.view'],
      );
      final tabs = visibleAdminTabs(owner);
      expect(tabs.any((t) => t.kind == AdminTabKind.overview), isTrue);
      expect(tabs.any((t) => t.kind == AdminTabKind.inventory), isTrue);
      expect(tabs.any((t) => t.kind == AdminTabKind.billing), isFalse);
    });

    test('refund falls back to backend role gate until permission is present', () {
      final receptionist = _session(role: 'RECEPTIONIST', permissions: const []);
      expect(receptionist.access.canRefundPayments, isTrue);

      final cashier = _session(role: 'CASHIER', permissions: const []);
      expect(cashier.access.canRefundPayments, isFalse);

      final cashierWithPerm = _session(
        role: 'CASHIER',
        permissions: ['payments.refund'],
      );
      expect(cashierWithPerm.access.canRefundPayments, isTrue);
    });

    test('default landing tab by ops role', () {
      expect(_session(role: 'CASHIER').access.defaultOpsLandingTab, 'pos');
      expect(_session(role: 'RECEPTIONIST').access.defaultOpsLandingTab, 'frontDesk');
      expect(_session(role: 'INVENTORY_MANAGER').access.defaultOpsLandingTab, 'inventory');
    });
  });
}
