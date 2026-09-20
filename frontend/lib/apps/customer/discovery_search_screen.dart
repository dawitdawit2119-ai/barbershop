import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';
import 'booking_flow_screen.dart';

class DiscoverySearchScreen extends StatefulWidget {
  final bool embedded;

  const DiscoverySearchScreen({super.key, this.embedded = false});

  @override
  State<DiscoverySearchScreen> createState() => _DiscoverySearchScreenState();
}

class _DiscoverySearchScreenState extends State<DiscoverySearchScreen> {
  final _queryCtrl = TextEditingController();
  Timer? _debounce;
  List<DiscoveryBranch> _results = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _queryCtrl.addListener(_onQueryChanged);
    if (widget.embedded) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _loadNearby());
    }
  }

  Future<void> _loadNearby() async {
    setState(() => _loading = true);
    final user = await LocationService.currentOrDefault();
    final results = await ApiService.getDiscoveryBranches(
        lat: user.latitude, lng: user.longitude, maxDistanceKm: 25);
    if (!mounted) return;
    setState(() {
      _results = results;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _search);
  }

  Future<void> _search() async {
    final query = _queryCtrl.text.trim();
    if (query.isEmpty) {
      setState(() {
        _results = [];
        _error = null;
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final results = await ApiService.getDiscoveryBranches(search: query);
    if (!mounted) return;
    setState(() {
      _results = results;
      _loading = false;
      _error = results.isEmpty ? 'No branches match "$query"' : null;
    });
  }

  void _selectBranch(DiscoveryBranch branch) {
    context.read<AppBranchState>().selectBranch(branch.id);
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const BookingFlowScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = context.watch<AppBranchState>().selectedBranchId;

    final body = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: KSearchBar(
            hint: 'Search by name, area, city…',
            controller: _queryCtrl,
          ),
        ),
        if (_loading)
          LinearProgressIndicator(
              color: KemekemColors.goldBright, minHeight: 2),
        Expanded(
          child: _loading && _results.isEmpty
              ? const KSkeletonList(count: 4, trailing: true)
              : _results.isEmpty && !_loading && _queryCtrl.text.trim().isEmpty
                  ? KEmptyState(
                      icon: Icons.search_rounded,
                      title: 'Search for a shop',
                      description:
                          'Type to search or browse nearby shops below.',
                    )
                  : _results.isEmpty && !_loading
                      ? KEmptyState(
                          icon: Icons.storefront_outlined,
                          title: 'No results',
                          description:
                              _error ?? 'Try a different name, area, or city.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: _results.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, index) {
                            final branch = _results[index];
                            return KFadeSlideIn(
                              index: index,
                              child: PremiumShopCard(
                                index: index,
                                name: branch.name,
                                area: branch.area,
                                barberCount: branch.barberCount,
                                distance: branch.distanceKm > 0
                                    ? '${branch.distanceKm.toStringAsFixed(1)} km'
                                    : branch.locationCity,
                                selected: branch.id == selectedId,
                                onTap: () => context
                                    .read<AppBranchState>()
                                    .selectBranch(branch.id),
                                onBook: () => _selectBranch(branch),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );

    if (widget.embedded) return body;

    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Find a shop'),
      ),
      body: body,
    );
  }
}
