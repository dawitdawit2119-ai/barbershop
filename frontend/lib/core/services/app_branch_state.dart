import 'package:flutter/foundation.dart';
import '../config/app_config.dart';
import '../models/auth_session.dart';
import '../models/models.dart';
import 'api_service.dart';

class AppBranchState extends ChangeNotifier {
  String _selectedBranchId;
  List<BranchOption> _branches = [];

  AppBranchState({String? initialBranchId})
      : _selectedBranchId = initialBranchId ?? AppConfig.boleBranchId;

  String get selectedBranchId => _selectedBranchId;

  List<BranchOption> get branches => List.unmodifiable(_branches);

  List<BranchOption> get activeBranches =>
      _branches.where((b) => b.active).toList(growable: false);

  Future<void> initFromSession(AuthSession? session) async {
    await refreshBranches();
    final preferred = session?.branchId;
    ensureActiveSelection(preferredId: preferred);
  }

  Future<void> refreshBranches() async {
    try {
      final loaded = await ApiService.listErpBranches();
      if (loaded.isNotEmpty) {
        _branches = loaded;
      }
    } catch (_) {
      // Keep last known branches on refresh failure.
    }
    notifyListeners();
  }

  /// Prefer [preferredId] when it is active; otherwise first active branch.
  void ensureActiveSelection({String? preferredId}) {
    final active = activeBranches;
    if (active.isEmpty) {
      if (preferredId != null && preferredId.isNotEmpty) {
        _selectedBranchId = preferredId;
      }
      notifyListeners();
      return;
    }

    final preferredActive = preferredId != null &&
        active.any((b) => b.id == preferredId);
    final currentActive = active.any((b) => b.id == _selectedBranchId);

    if (preferredActive) {
      _selectedBranchId = preferredId;
    } else if (!currentActive) {
      _selectedBranchId = active.first.id;
    }
    notifyListeners();
  }

  void selectBranch(String branchId) {
    final match = _branches.where((b) => b.id == branchId);
    if (match.isNotEmpty && !match.first.active) {
      return;
    }
    if (_selectedBranchId == branchId) return;
    _selectedBranchId = branchId;
    notifyListeners();
  }

  void onBranchesUpdated(List<BranchOption> branches) {
    _branches = branches;
    ensureActiveSelection(preferredId: _selectedBranchId);
  }
}
