import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api/platform_api.dart';
import '../../core/services/auth_state.dart';

class PlatformConsoleScreen extends StatefulWidget {
  const PlatformConsoleScreen({super.key});

  @override
  State<PlatformConsoleScreen> createState() => _PlatformConsoleScreenState();
}

class _PlatformConsoleScreenState extends State<PlatformConsoleScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  List<PlatformTenant> _tenants = [];
  List<PlatformAuditEntry> _audit = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      PlatformApi.listTenants(),
      PlatformApi.listPlatformAudit(),
    ]);
    if (!mounted) return;
    setState(() {
      _tenants = results[0] as List<PlatformTenant>;
      _audit = results[1] as List<PlatformAuditEntry>;
      _loading = false;
    });
  }

  Future<void> _createTenant() async {
    final orgCtrl = TextEditingController();
    final branchCtrl = TextEditingController(text: 'Main Branch');
    final areaCtrl = TextEditingController(text: 'Bole');
    final emailCtrl = TextEditingController();
    final passwordCtrl = TextEditingController(text: 'password123');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create tenant'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: orgCtrl, decoration: const InputDecoration(labelText: 'Organization name')),
              TextField(controller: branchCtrl, decoration: const InputDecoration(labelText: 'First branch')),
              TextField(controller: areaCtrl, decoration: const InputDecoration(labelText: 'Area')),
              TextField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Owner email')),
              TextField(controller: passwordCtrl, decoration: const InputDecoration(labelText: 'Owner password'), obscureText: true),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final result = await PlatformApi.createTenant(
      organizationName: orgCtrl.text.trim(),
      branchName: branchCtrl.text.trim(),
      area: areaCtrl.text.trim(),
      ownerEmail: emailCtrl.text.trim(),
      ownerPassword: passwordCtrl.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Tenant created' : (result.error ?? 'Create failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _extendTrial(PlatformTenantDetail detail) async {
    final daysCtrl = TextEditingController(text: '7');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Extend trial — ${detail.name}'),
        content: TextField(
          controller: daysCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Days to add'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Extend')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final days = int.tryParse(daysCtrl.text.trim()) ?? 0;
    if (days <= 0) return;

    final result = await PlatformApi.updateTenantSubscription(
      organizationId: detail.organizationId,
      extendTrialDays: days,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Trial extended by $days days' : (result.error ?? 'Update failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _setStatus(PlatformTenantDetail detail) async {
    var status = detail.status;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Update subscription status'),
          content: DropdownButtonFormField<String>(
            key: ValueKey(status),
            initialValue: ['TRIAL', 'ACTIVE', 'GRACE', 'SUSPENDED', 'CANCELLED'].contains(status)
                ? status
                : 'ACTIVE',
            items: const [
              DropdownMenuItem(value: 'TRIAL', child: Text('TRIAL')),
              DropdownMenuItem(value: 'ACTIVE', child: Text('ACTIVE')),
              DropdownMenuItem(value: 'GRACE', child: Text('GRACE')),
              DropdownMenuItem(value: 'SUSPENDED', child: Text('SUSPENDED')),
              DropdownMenuItem(value: 'CANCELLED', child: Text('CANCELLED')),
            ],
            onChanged: (v) => setDialog(() => status = v ?? status),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;

    final result = await PlatformApi.updateTenantSubscription(
      organizationId: detail.organizationId,
      status: status,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Status updated' : (result.error ?? 'Update failed'))),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _openTenant(PlatformTenant tenant) async {
    final detail = await PlatformApi.getTenant(tenant.organizationId);
    if (!mounted || detail == null) return;
    final users = await PlatformApi.listTenantUsers(tenant.organizationId);
    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(detail.name),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Plan: ${detail.planName}\n'
                  'Status: ${detail.status}\n'
                  'Branches: ${detail.branchCount}\n'
                  'Barbers: ${detail.barberCount}\n'
                  'Staff: ${detail.staffCount}',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _extendTrial(detail);
                      },
                      child: const Text('Extend trial'),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _setStatus(detail);
                      },
                      child: const Text('Set status'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Impersonate user', style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                if (users.isEmpty)
                  const Text('No users found', style: TextStyle(color: Colors.grey))
                else
                  ...users.take(8).map((u) {
                    final email = u['email']?.toString() ?? '';
                    final role = u['role']?.toString() ?? '';
                    final id = u['id']?.toString() ?? u['userId']?.toString();
                    return ListTile(
                      dense: true,
                      title: Text(email),
                      subtitle: Text(role),
                      trailing: TextButton(
                        onPressed: () async {
                          final authState = context.read<AuthState>();
                          final confirm = await showDialog<bool>(
                            context: ctx,
                            builder: (c) => AlertDialog(
                              title: const Text('Confirm Impersonation'),
                              content: Text(
                                'Are you sure you want to log in as $email? '
                                'All actions performed will be logged under your super admin audit log.',
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                                ElevatedButton(onPressed: () => Navigator.pop(c, true), child: const Text('Impersonate')),
                              ],
                            ),
                          );
                          if (confirm != true) return;
                          if (!mounted) return;
                          final session = await PlatformApi.impersonate(
                            organizationId: tenant.organizationId,
                            targetUserId: id,
                            targetEmail: email,
                          );
                          if (!mounted) return;
                          if (session == null || session.token.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Impersonation failed')),
                            );
                            return;
                          }
                          await authState.applySession(session);
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Now acting as $email')),
                          );
                        },
                        child: const Text('Enter'),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Platform Console'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Tenants'),
            Tab(text: 'Audit'),
          ],
        ),
        actions: [
          IconButton(onPressed: _createTenant, icon: const Icon(Icons.add_business), tooltip: 'Create tenant'),
          IconButton(onPressed: () => context.read<AuthState>().logout(), icon: const Icon(Icons.logout)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createTenant,
        icon: const Icon(Icons.add),
        label: const Text('New tenant'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabs,
              children: [
                RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _tenants.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (_, i) {
                      final t = _tenants[i];
                      return ListTile(
                        title: Text(t.name),
                        subtitle: Text('${t.planName} · ${t.status}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _openTenant(t),
                      );
                    },
                  ),
                ),
                RefreshIndicator(
                  onRefresh: _load,
                  child: _audit.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            Center(child: Text('No platform actions recorded yet.', style: TextStyle(color: Colors.grey))),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _audit.length,
                          separatorBuilder: (_, __) => const Divider(),
                          itemBuilder: (_, i) {
                            final e = _audit[i];
                            return ListTile(
                              title: Text(e.action),
                              subtitle: Text(
                                '${e.entityName}'
                                '${e.entityId != null ? ' · ${e.entityId!.length > 8 ? e.entityId!.substring(0, 8) : e.entityId}' : ''}'
                                '\n${e.userEmail}'
                                '${e.createdAt != null ? ' · ${e.createdAt}' : ''}',
                              ),
                              isThreeLine: true,
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}
