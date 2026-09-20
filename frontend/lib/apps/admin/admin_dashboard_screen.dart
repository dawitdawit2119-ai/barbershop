import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/auth_session.dart';
import '../../core/services/auth_state.dart';
import '../../core/theme/kemekem_theme.dart';
import '../auth/account_settings_screen.dart';

import 'admin_ai_tab.dart';
import 'admin_audit_tab.dart';
import 'admin_billing_tab.dart';
import 'admin_availability_tab.dart';
import 'admin_branches_tab.dart';
import 'admin_chairs_tab.dart';
import 'admin_crm_tab.dart';
import 'admin_demand_tab.dart';
import 'admin_economics_tab.dart';
import 'admin_erp_tab.dart';
import 'admin_finance_tab.dart';
import 'admin_front_desk_tab.dart';
import 'admin_inventory_tab.dart';
import 'admin_live_shop_tab.dart';
import 'admin_overview_tab.dart';
import 'admin_payments_tab.dart';
import 'admin_management_tab.dart';
import 'admin_marketing_tab.dart';
import 'admin_notifications_tab.dart';
import 'admin_pos_tab.dart';
import 'admin_payroll_tab.dart';
import 'admin_pricing_tab.dart';
import 'admin_procurement_tab.dart';
import 'admin_reviews_tab.dart';
import 'admin_settings_tab.dart';
import 'admin_tab_config.dart';
import 'admin_verifier_tab.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> with SingleTickerProviderStateMixin {
  TabController? _tabController;
  List<AdminTabDef> _visibleTabs = [];

  bool _sameTabs(List<AdminTabDef> a, List<AdminTabDef> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].kind != b[i].kind) return false;
    }
    return true;
  }

  void _syncTabs(AuthSession session) {
    final tabs = visibleAdminTabs(session);
    if (_sameTabs(tabs, _visibleTabs)) return;

    final previousKind = _tabController != null &&
            _visibleTabs.isNotEmpty &&
            _tabController!.index < _visibleTabs.length
        ? _visibleTabs[_tabController!.index].kind
        : null;

    _tabController?.dispose();
    _visibleTabs = tabs;

    if (_visibleTabs.isEmpty) {
      _tabController = null;
      return;
    }

    var initialIndex = 0;
    if (previousKind != null) {
      final idx = _visibleTabs.indexWhere((tab) => tab.kind == previousKind);
      if (idx >= 0) initialIndex = idx;
    } else {
      initialIndex = defaultAdminTabIndex(session, _visibleTabs);
    }

    _tabController = TabController(
      length: _visibleTabs.length,
      vsync: this,
      initialIndex: initialIndex,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = context.watch<AuthState>().session;
    if (session != null) {
      _syncTabs(session);
    }
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  Widget _buildTabContent(AdminTabKind kind) {
    switch (kind) {
      case AdminTabKind.overview:
        return const AdminOverviewTab();
      case AdminTabKind.frontDesk:
        return const AdminFrontDeskTab();
      case AdminTabKind.pos:
        return const AdminPosTab();
      case AdminTabKind.payments:
        return const AdminPaymentsTab();
      case AdminTabKind.verifier:
        return const AdminVerifierTab();
      case AdminTabKind.liveShop:
        return const AdminLiveShopTab();
      case AdminTabKind.inventory:
        return const AdminInventoryTab();
      case AdminTabKind.economics:
        return const AdminEconomicsTab();
      case AdminTabKind.finance:
        return const AdminFinanceTab();
      case AdminTabKind.chairs:
        return const AdminChairsTab();
      case AdminTabKind.manage:
        return const AdminManagementTab();
      case AdminTabKind.branches:
        return const AdminBranchesTab();
      case AdminTabKind.settings:
        return const AdminSettingsTab();
      case AdminTabKind.availability:
        return const AdminAvailabilityTab();
      case AdminTabKind.crm:
        return const AdminCrmTab();
      case AdminTabKind.notifications:
        return const AdminNotificationsTab();
      case AdminTabKind.procurement:
        return const AdminProcurementTab();
      case AdminTabKind.reviews:
        return const AdminReviewsTab();
      case AdminTabKind.users:
        return const AdminErpTab(initialSection: AdminErpSection.users);
      case AdminTabKind.roles:
        return const AdminErpTab(initialSection: AdminErpSection.roles);
      case AdminTabKind.audit:
        return const AdminAuditTab();
      case AdminTabKind.billing:
        return const AdminBillingTab();
      case AdminTabKind.payroll:
        return const AdminPayrollTab();
      case AdminTabKind.demand:
        return const AdminDemandTab();
      case AdminTabKind.marketing:
        return const AdminMarketingTab();
      case AdminTabKind.pricing:
        return const AdminPricingTab();
      case AdminTabKind.ai:
        return const AdminAiTab();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_visibleTabs.isEmpty || _tabController == null) {
      return const Scaffold(
        backgroundColor: KemekemColors.bg,
        body: Center(
          child: Text(
            'No admin modules available for your role.',
            style: TextStyle(color: KemekemColors.textSecondary),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: KemekemColors.surfaceElevated,
        elevation: 0,
        title: Text('Kemekem Ops', style: kemekemDisplay(context, size: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.account_circle_outlined, color: KemekemColors.goldBright, size: 24),
            tooltip: 'Account & Settings',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AccountSettingsScreen()),
            ),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(42),
          child: Material(
            color: KemekemColors.surfaceElevated,
            child: TabBar(
              controller: _tabController,
              indicatorColor: KemekemColors.goldBright,
              labelColor: KemekemColors.goldBright,
              unselectedLabelColor: KemekemColors.textMuted,
              isScrollable: true,
              tabs: _visibleTabs.map((tab) => Tab(text: tab.label)).toList(),
            ),
          ),
        ),
      ),
      body: TabBarView(

        controller: _tabController,
        children: _visibleTabs.map((tab) => _buildTabContent(tab.kind)).toList(),
      ),
    );
  }
}
