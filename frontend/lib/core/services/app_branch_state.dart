import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/auth_session.dart';
import '../models/models.dart';
import '../rbac/rbac.dart';
import 'api_service.dart';

/// Which branch the current user is looking at / working in.
///
/// * Ops roles (admin, owner, manager, reception…) load the ERP branch list.
/// * Customers and barbers use the public booking branch list, since the ERP endpoint
///   is admin-only and would 403 (which previously left the list empty and pinned everyone
///   to a hard-coded seed branch).
/// * The last selection is persisted per user so it survives restarts.
class AppBranchState extends ChangeNotifier {
  static const _prefsKeyPrefix = 'selected_branch_';

  String _selectedBranchId;
  List<BranchOption> _branches = [];
  bool _loading = false;
  String? _userKey;

  AppBranchState({String? initialBranchId}) : _selectedBranchId = initialBranchId ?? '';

  /// Empty until a branch has been resolved. Screens must treat '' as "no branch yet".
  String get selectedBranchId => _selectedBranchId;
  bool get hasBranch => _selectedBranchId.isNotEmpty;
  bool get loading => _loading;

  List<BranchOption> get branches => List.unmodifiable(_branches);

  List<BranchOption> get activeBranches => _branches.where((b) => b.active).toList(growable: false);

  BranchOption? get selectedBranch {
    for (final b in _branches) {
      if (b.id == _selectedBranchId) return b;
    }
    return null;
  }

  Future<void> initFromSession(AuthSession? session) async {
    _userKey = session?.userId;
    final remembered = await _readRemembered();
    await refreshBranches(session: session);
    // Priority: the branch the account is assigned to, then the remembered choice, then first active.
    final preferred = (session?.branchId?.isNotEmpty ?? false) ? session!.branchId : remembered;
    ensureActiveSelection(preferredId: preferred);
  }

  Future<void> refreshBranches({AuthSession? session}) async {
    _loading = true;
    notifyListeners();
    try {
      final useErp = session != null && session.appRole.shell == AppShellKind.ops;
      final loaded = useErp ? await ApiService.listErpBranches() : await ApiService.getBookingBranches();
      if (loaded.isNotEmpty) {
        _branches = loaded;
      } else if (useErp) {
        // Fallback for ops accounts whose org has no ERP branches yet.
        final public = await ApiService.getBookingBranches();
        if (public.isNotEmpty) _branches = public;
      }
    } catch (_) {
      // Keep last known branches on refresh failure.
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Prefer [preferredId] when it is active; otherwise keep the current one if active; else first active.
  void ensureActiveSelection({String? preferredId}) {
    final active = activeBranches;
    if (active.isEmpty) {
      if (preferredId != null && preferredId.isNotEmpty) {
        _selectedBranchId = preferredId;
      }
      notifyListeners();
      return;
    }

    final preferredActive = preferredId != null && active.any((b) => b.id == preferredId);
    final currentActive = active.any((b) => b.id == _selectedBranchId);

    if (preferredActive) {
      _selectedBranchId = preferredId;
    } else if (!currentActive) {
      _selectedBranchId = active.first.id;
    }
    _remember();
    notifyListeners();
  }

  void selectBranch(String branchId) {
    final match = _branches.where((b) => b.id == branchId);
    if (match.isNotEmpty && !match.first.active) {
      return;
    }
    if (_selectedBranchId == branchId) return;
    _selectedBranchId = branchId;
    _remember();
    notifyListeners();
  }

  void onBranchesUpdated(List<BranchOption> branches) {
    _branches = branches;
    ensureActiveSelection(preferredId: _selectedBranchId);
  }

  void clear() {
    _selectedBranchId = '';
    _branches = [];
    _userKey = null;
    notifyListeners();
  }

  Future<String?> _readRemembered() async {
    if (_userKey == null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('$_prefsKeyPrefix$_userKey');
    } catch (_) {
      return null;
    }
  }

  void _remember() {
    if (_userKey == null || _selectedBranchId.isEmpty) return;
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setString('$_prefsKeyPrefix$_userKey', _selectedBranchId))
        .catchError((_) => false);
  }
}
