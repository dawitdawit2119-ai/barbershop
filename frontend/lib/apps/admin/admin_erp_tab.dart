import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/rbac/rbac.dart';
import '../../core/services/api/admin_api.dart';
import '../../core/services/api_result.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_state.dart';

enum AdminErpSection { users, roles }

class AdminErpTab extends StatefulWidget {
  final AdminErpSection initialSection;

  const AdminErpTab({super.key, required this.initialSection});

  @override
  State<AdminErpTab> createState() => _AdminErpTabState();
}

class _AdminErpTabState extends State<AdminErpTab> {
  List<ErpUserSummary> _users = [];
  List<ErpRoleSummary> _roles = [];
  List<ErpPermissionOption> _permissionCatalog = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (widget.initialSection == AdminErpSection.users) {
        final results = await Future.wait([
          ApiService.listErpUsers(),
          ApiService.listErpRoles(),
        ]);
        _users = results[0] as List<ErpUserSummary>;
        _roles = results[1] as List<ErpRoleSummary>;
      } else {
        final context = await ApiService.getErpContext();
        _roles = context?.roles.isNotEmpty == true
            ? context!.roles
            : await ApiService.listErpRoles();
        _permissionCatalog = context?.permissionCatalog ?? [];
        if (_permissionCatalog.isEmpty) {
          _permissionCatalog = await ApiService.getErpPermissionCatalog();
        }
      }
    } catch (e) {
      _error = e.toString();
    }

    if (mounted) setState(() => _loading = false);
  }

  bool get _canManage {
    final session = context.read<AuthState>().session;
    if (session == null) return false;
    if (widget.initialSection == AdminErpSection.users) {
      return session.access.canManageUsers;
    }
    return session.access.canManageRoles;
  }

  bool get _canEditSystemRoles {
    return context.read<AuthState>().session?.appRole == AppRole.owner;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: widget.initialSection == AdminErpSection.users ? _buildUsers() : _buildRoles(),
    );
  }

  Widget _buildUsers() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Text('Staff accounts', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Spacer(),
            if (_canManage)
              IconButton(
                icon: const Icon(Icons.person_add, color: Colors.amber),
                tooltip: 'Add staff',
                onPressed: () => _showUserDialog(),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_users.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No users found')),
          )
        else
          ..._users.map((user) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  title: Text(user.displayName.isNotEmpty ? user.displayName : user.email),
                  subtitle: Text(
                    [
                      user.roleName ?? user.role,
                      if (user.branchName != null) user.branchName!,
                      if (user.barberId != null) 'Linked barber',
                    ].join(' • '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_canManage)
                        IconButton(
                          tooltip: 'Resend invite',
                          icon: const Icon(Icons.mail_outline, size: 18),
                          onPressed: user.active ? () => _resendInvite(user) : null,
                        ),
                      if (_canManage)
                        IconButton(
                          tooltip: user.active ? 'Deactivate' : 'Activate',
                          icon: Icon(
                            user.active ? Icons.toggle_on : Icons.toggle_off,
                            color: user.active ? Colors.green : Colors.grey,
                          ),
                          onPressed: () => _toggleUserActive(user),
                        )
                      else
                        Icon(
                          user.active ? Icons.check_circle : Icons.cancel,
                          color: user.active ? Colors.green : Colors.red,
                          size: 18,
                        ),
                      if (_canManage)
                        IconButton(
                          icon: const Icon(Icons.edit, size: 18),
                          onPressed: () => _showUserDialog(existing: user),
                        ),
                    ],
                  ),
                ),
              )),
      ],
    );
  }

  Widget _buildRoles() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Text('Roles & permissions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const Spacer(),
            if (_canManage)
              IconButton(
                icon: const Icon(Icons.add_moderator, color: Colors.amber),
                tooltip: 'Custom role',
                onPressed: () => _showRoleDialog(),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_roles.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('No roles found')),
          )
        else
          ..._roles.map((role) {
            final canEdit = _canManage && (!role.system || _canEditSystemRoles);
            return Card(
              color: Colors.grey.shade900,
              margin: const EdgeInsets.only(bottom: 10),
              child: ExpansionTile(
                title: Text(role.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${role.code}${role.system ? ' • system' : ''} • ${role.permissions.length} perms'),
                trailing: canEdit
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, size: 18, color: Colors.amber),
                            onPressed: () => _showRoleDialog(existing: role),
                          ),
                          if (!role.system)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: Colors.redAccent),
                              onPressed: () => _deleteRole(role),
                            ),
                        ],
                      )
                    : null,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: role.permissions
                          .map((p) => Chip(label: Text(p, style: const TextStyle(fontSize: 11))))
                          .toList(),
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Future<void> _toggleUserActive(ErpUserSummary user) async {
    final result = await ApiService.updateErpUser(userId: user.id, active: !user.active);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? (user.active ? 'User deactivated' : 'User activated')
              : (result.error ?? 'Failed'),
        ),
      ),
    );
    if (result.isSuccess) _load();
  }

  Future<void> _resendInvite(ErpUserSummary user) async {
    final result = await ApiService.resendErpInvite(user.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Invite resent to ${user.email}' : (result.error ?? 'Failed'))),
    );
  }

  Future<void> _deleteRole(ErpRoleSummary role) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Disable ${role.name}?'),
        content: const Text('Users assigned to this role may lose access.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Disable')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final result = await AdminApi.deleteErpRole(role.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Role disabled' : (result.error ?? 'Failed'))),
    );
    if (result.isSuccess) _load();
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
  }

  Future<void> _showUserDialog({ErpUserSummary? existing}) async {
    final emailCtrl = TextEditingController(text: existing?.email ?? '');
    final nameCtrl = TextEditingController(text: existing?.displayName ?? '');
    final passwordCtrl = TextEditingController();
    String? selectedRoleId = existing?.roleId ?? (_roles.isNotEmpty ? _roles.first.id : null);
    String? selectedBranchId = existing?.branchId;
    String? selectedBarberId = existing?.barberId;
    bool active = existing?.active ?? true;
    bool sendInvite = existing == null;
    String? dialogError;
    List<AdminBarberDto> barbers = [];
    var loadingBarbers = false;

    if (_roles.isEmpty) {
      _roles = await ApiService.listErpRoles();
    }
    final branches = await ApiService.listErpBranches();
    if (selectedBranchId != null) {
      barbers = await ApiService.listAdminBarbers(selectedBranchId);
    }

    Future<void> loadBarbers(String? branchId, void Function(void Function()) setDialogState) async {
      if (branchId == null || branchId.isEmpty) {
        setDialogState(() {
          barbers = [];
          selectedBarberId = null;
          loadingBarbers = false;
        });
        return;
      }
      setDialogState(() => loadingBarbers = true);
      final loaded = await ApiService.listAdminBarbers(branchId);
      setDialogState(() {
        barbers = loaded;
        if (selectedBarberId != null && !barbers.any((b) => b.id == selectedBarberId)) {
          selectedBarberId = null;
        }
        loadingBarbers = false;
      });
    }

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            backgroundColor: Colors.grey.shade900,
            title: Text(existing == null ? 'Add staff' : 'Edit user'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (dialogError != null) ...[
                    Text(dialogError!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                    const SizedBox(height: 8),
                  ],
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    enabled: existing == null,
                  ),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Display name')),
                  if (existing == null)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Email invite to set password'),
                      subtitle: const Text('Staff receives a link instead of a shared password'),
                      value: sendInvite,
                      onChanged: (v) => setDialogState(() => sendInvite = v),
                    ),
                  if (existing != null || !sendInvite)
                    TextField(
                      controller: passwordCtrl,
                      decoration: InputDecoration(
                        labelText: existing == null
                            ? 'Password (min 8 characters)'
                            : 'New password (optional)',
                      ),
                      obscureText: true,
                    ),
                  if (_roles.isNotEmpty)
                    DropdownButtonFormField<String>(
                      key: ValueKey('role-$selectedRoleId'),
                      initialValue: selectedRoleId,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: _roles
                          .map((r) => DropdownMenuItem(value: r.id, child: Text(r.name)))
                          .toList(),
                      onChanged: (v) => setDialogState(() => selectedRoleId = v),
                    ),
                  if (branches.isNotEmpty)
                    DropdownButtonFormField<String>(
                      key: ValueKey('branch-$selectedBranchId'),
                      initialValue: selectedBranchId,
                      decoration: const InputDecoration(labelText: 'Branch (optional)'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('No branch')),
                        ...branches.map((b) => DropdownMenuItem(
                              value: b.id,
                              child: Text('${b.name}${b.active ? '' : ' (inactive)'}'),
                            )),
                      ],
                      onChanged: (v) async {
                        setDialogState(() {
                          selectedBranchId = v;
                          selectedBarberId = null;
                        });
                        await loadBarbers(v, setDialogState);
                      },
                    ),
                  if (selectedBranchId != null)
                    loadingBarbers
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: LinearProgressIndicator(color: Colors.amber),
                          )
                        : DropdownButtonFormField<String>(
                            key: ValueKey('barber-$selectedBarberId-${barbers.length}'),
                            initialValue: selectedBarberId,
                            decoration: const InputDecoration(labelText: 'Link barber profile (optional)'),
                            items: [
                              const DropdownMenuItem(value: null, child: Text('No barber link')),
                              ...barbers.map(
                                (b) => DropdownMenuItem(value: b.id, child: Text(b.fullName)),
                              ),
                            ],
                            onChanged: (v) => setDialogState(() => selectedBarberId = v),
                          ),
                  if (existing != null)
                    SwitchListTile(
                      title: const Text('Active'),
                      value: active,
                      onChanged: (v) => setDialogState(() => active = v),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  final email = emailCtrl.text.trim();
                  final name = nameCtrl.text.trim();
                  final password = passwordCtrl.text;
                  if (email.isEmpty || name.isEmpty || selectedRoleId == null) {
                    setDialogState(() => dialogError = 'Email, display name, and role are required');
                    return;
                  }
                  if (existing == null && !_isValidEmail(email)) {
                    setDialogState(() => dialogError = 'Enter a valid email address');
                    return;
                  }
                  if (existing == null && !sendInvite && password.length < 8) {
                    setDialogState(() => dialogError = 'Password must be at least 8 characters');
                    return;
                  }
                  if (existing != null && password.isNotEmpty && password.length < 8) {
                    setDialogState(() => dialogError = 'Password must be at least 8 characters');
                    return;
                  }

                  final ApiResult<ErpUserSummary> result;
                  if (existing == null && sendInvite) {
                    result = await ApiService.inviteErpUser(
                      email: email,
                      displayName: name,
                      roleId: selectedRoleId!,
                      branchId: selectedBranchId,
                      barberId: selectedBarberId,
                    );
                  } else if (existing == null) {
                    result = await ApiService.createErpUser(
                      email: email,
                      password: password,
                      displayName: name,
                      roleId: selectedRoleId!,
                      branchId: selectedBranchId,
                      barberId: selectedBarberId,
                    );
                  } else {
                    result = await ApiService.updateErpUser(
                      userId: existing.id,
                      displayName: name,
                      roleId: selectedRoleId!,
                      branchId: selectedBranchId,
                      barberId: selectedBarberId,
                      password: password.isEmpty ? null : password,
                      active: active,
                      clearBranch: selectedBranchId == null,
                      clearBarber: selectedBarberId == null,
                    );
                  }

                  if (!ctx.mounted) return;
                  if (!result.isSuccess) {
                    setDialogState(() => dialogError = result.error ?? 'Could not save user');
                    return;
                  }

                  Navigator.pop(ctx);
                  if (mounted) {
                    _load();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          existing == null
                              ? (sendInvite ? 'Invite sent' : 'User created')
                              : 'User updated',
                        ),
                      ),
                    );
                  }
                },
                child: Text(
                  existing == null ? (sendInvite ? 'Send invite' : 'Create') : 'Save',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showRoleDialog({ErpRoleSummary? existing}) async {
    if (_permissionCatalog.isEmpty) {
      _permissionCatalog = await ApiService.getErpPermissionCatalog();
    }

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final selected = Set<String>.from(existing?.permissions ?? {});
    final isSystem = existing?.system == true;
    String? dialogError;

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final byModule = <String, List<ErpPermissionOption>>{};
          for (final p in _permissionCatalog) {
            byModule.putIfAbsent(p.module, () => []).add(p);
          }

          return AlertDialog(
            backgroundColor: Colors.grey.shade900,
            title: Text(existing == null ? 'Create role' : 'Edit ${existing.name}'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dialogError != null) ...[
                      Text(dialogError!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                      const SizedBox(height: 8),
                    ],
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(labelText: 'Name'),
                      enabled: !isSystem,
                    ),
                    TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description')),
                    const SizedBox(height: 12),
                    const Text('Permissions', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
                    const SizedBox(height: 8),
                    if (_permissionCatalog.isEmpty)
                      const Text('Permission catalog unavailable', style: TextStyle(color: Colors.grey))
                    else
                      ...byModule.entries.map((entry) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(entry.key.toUpperCase(), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            ...entry.value.map(
                              (p) => CheckboxListTile(
                                dense: true,
                                title: Text(p.label, style: const TextStyle(fontSize: 13)),
                                subtitle: Text(
                                  p.description.isNotEmpty ? p.description : p.code,
                                  style: const TextStyle(fontSize: 10, color: Colors.grey),
                                ),
                                value: selected.contains(p.code),
                                onChanged: (v) {
                                  setDialogState(() {
                                    if (v == true) {
                                      selected.add(p.code);
                                    } else {
                                      selected.remove(p.code);
                                    }
                                  });
                                },
                              ),
                            ),
                          ],
                        );
                      }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) {
                    setDialogState(() => dialogError = 'Role name is required');
                    return;
                  }
                  final result = existing == null
                      ? await ApiService.createErpRole(
                          name: nameCtrl.text.trim(),
                          description: descCtrl.text.trim(),
                          permissionCodes: selected.toList(),
                        )
                      : await ApiService.updateErpRole(
                          roleId: existing.id,
                          name: nameCtrl.text.trim(),
                          description: descCtrl.text.trim(),
                          permissionCodes: selected.toList(),
                        );
                  if (!ctx.mounted) return;
                  if (!result.isSuccess) {
                    setDialogState(() => dialogError = result.error ?? 'Could not save role');
                    return;
                  }
                  Navigator.pop(ctx);
                  if (mounted) {
                    _load();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(existing == null ? 'Role created' : 'Role updated')),
                    );
                  }
                },
                child: Text(existing == null ? 'Create' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
  }
}
