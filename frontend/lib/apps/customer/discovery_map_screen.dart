import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/location_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';
import 'booking_flow_screen.dart';
import 'widgets/branch_detail_sheet.dart';

class DiscoveryMapScreen extends StatefulWidget {
  final bool embedded;

  const DiscoveryMapScreen({super.key, this.embedded = false});

  @override
  State<DiscoveryMapScreen> createState() => _DiscoveryMapScreenState();
}

class _DiscoveryMapScreenState extends State<DiscoveryMapScreen> {
  final _mapController = MapController();
  LatLng _userLocation = LocationService.defaultCenter;
  List<DiscoveryBranch> _branches = [];
  DiscoveryBranch? _selected;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<DiscoveryBranch> get _mappedBranches => _branches
      .where((b) => b.latitude != null && b.longitude != null)
      .toList();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final user = await LocationService.currentOrDefault();
    final branches = await ApiService.getDiscoveryBranches(
      lat: user.latitude,
      lng: user.longitude,
      maxDistanceKm: 25,
    );

    if (!mounted) return;

    setState(() {
      _userLocation = user;
      _branches = branches;
      _loading = false;
      _error = branches.isEmpty ? 'No shops listed on the map yet' : null;
      if (_selected == null && _mappedBranches.isNotEmpty) {
        _selected = _mappedBranches.first;
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _fitMapToContent());
  }

  void _fitMapToContent() {
    final points = <LatLng>[_userLocation];
    for (final branch in _mappedBranches) {
      points.add(LatLng(branch.latitude!, branch.longitude!));
    }
    if (points.length == 1) {
      _mapController.move(_userLocation, 13);
      return;
    }
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(points),
        padding: const EdgeInsets.fromLTRB(48, 120, 48, 220),
      ),
    );
  }

  void _selectBranch(DiscoveryBranch branch) {
    setState(() => _selected = branch);
    if (branch.latitude != null && branch.longitude != null) {
      _mapController.move(LatLng(branch.latitude!, branch.longitude!), 15);
    }
  }

  void _bookSelected() {
    final branch = _selected;
    if (branch == null) return;
    context.read<AppBranchState>().selectBranch(branch.id);
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const BookingFlowScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = context.watch<AppBranchState>().selectedBranchId;
    final selected = _selected;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (_loading)
          ColoredBox(
            color: KemekemColors.bg,
            child: SafeArea(child: KSkeletonScreen(showStats: false, rows: 3)),
          )
        else if (_error != null && _mappedBranches.isEmpty)
          ColoredBox(
            color: KemekemColors.bg,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.map_outlined,
                        size: 48, color: KemekemColors.textMuted),
                    const SizedBox(height: 16),
                    Text(_error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: KemekemColors.textMuted)),
                    const SizedBox(height: 16),
                    KPrimaryButton(label: 'Retry', onPressed: _load),
                  ],
                ),
              ),
            ),
          )
        else
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _userLocation,
              initialZoom: 13,
              interactionOptions:
                  const InteractionOptions(flags: InteractiveFlag.all),
              onTap: (_, __) => setState(() {}),
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png',
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'com.kemekem.barbershop',
              ),
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: _userLocation,
                    radius: 12,
                    color: Colors.blue.withValues(alpha: 0.25),
                    borderColor: Colors.blueAccent,
                    borderStrokeWidth: 2,
                    useRadiusInMeter: false,
                  ),
                ],
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: _userLocation,
                    width: 36,
                    height: 36,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.blueAccent,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                              color: Colors.blue.withValues(alpha: 0.4),
                              blurRadius: 8)
                        ],
                      ),
                      child: const Icon(Icons.person_pin_circle,
                          color: Colors.white, size: 18),
                    ),
                  ),
                  ..._mappedBranches.map((branch) {
                    final isSelected = branch.id == selected?.id;
                    final isActiveBranch = branch.id == selectedId;
                    return Marker(
                      point: LatLng(branch.latitude!, branch.longitude!),
                      width: isSelected ? 52 : 44,
                      height: isSelected ? 52 : 44,
                      child: Semantics(
                        button: true,
                        selected: isSelected,
                        label:
                            '${branch.name}${isActiveBranch ? ', your branch' : ''}',
                        child: GestureDetector(
                          onTap: () => _selectBranch(branch),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? KemekemColors.goldBright
                                  : KemekemColors.surfaceElevated,
                              border: Border.all(
                                color: isActiveBranch
                                    ? Colors.white
                                    : KemekemColors.gold,
                                width: isSelected ? 3 : 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: KemekemColors.gold.withValues(
                                      alpha: isSelected ? 0.45 : 0.2),
                                  blurRadius: isSelected ? 16 : 8,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.content_cut_rounded,
                              color: isSelected
                                  ? Colors.black
                                  : KemekemColors.goldBright,
                              size: isSelected ? 22 : 18,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ],
          ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, widget.embedded ? 4 : 8, 12, 0),
            child: Row(
              children: [
                if (!widget.embedded) ...[
                  _MapIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: 'Back',
                      onTap: () => Navigator.pop(context)),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color:
                          KemekemColors.surfaceElevated.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(KemekemRadii.pill),
                      border: Border.all(color: KemekemColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.map_rounded,
                            color: KemekemColors.goldBright, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${_mappedBranches.length} shops nearby',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _MapIconButton(
                    icon: Icons.my_location_rounded,
                    tooltip: 'My location',
                    onTap: () {
                      _mapController.move(_userLocation, 14);
                    }),
              ],
            ),
          ),
        ),
        if (!_loading && _mappedBranches.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: selected != null ? 0 : 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected == null)
                  SizedBox(
                    height: 118,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: _mappedBranches.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, index) {
                        final branch = _mappedBranches[index];
                        return KFadeSlideIn(
                          index: index,
                          child: _MapPreviewCard(
                            branch: branch,
                            selected: branch.id == selectedId,
                            onTap: () => _selectBranch(branch),
                          ),
                        );
                      },
                    ),
                  )
                else
                  BranchDetailSheet(
                    branch: selected,
                    isSelected: selected.id == selectedId,
                    onSelect: () => context
                        .read<AppBranchState>()
                        .selectBranch(selected.id),
                    onBook: _bookSelected,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MapIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MapIconButton(
      {required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: KemekemColors.surfaceElevated.withValues(alpha: 0.92),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, color: KemekemColors.textPrimary, size: 22),
          ),
        ),
      ),
    );
  }
}

class _MapPreviewCard extends StatelessWidget {
  final DiscoveryBranch branch;
  final bool selected;
  final VoidCallback onTap;

  const _MapPreviewCard({
    required this.branch,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${branch.name}, ${branch.area}',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 220,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: KemekemColors.surfaceElevated.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(KemekemRadii.lg),
            border: Border.all(
                color:
                    selected ? KemekemColors.goldBright : KemekemColors.border,
                width: selected ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(branch.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                branch.distanceKm > 0
                    ? '${branch.distanceKm.toStringAsFixed(1)} km · ${branch.area}'
                    : branch.area,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    TextStyle(color: KemekemColors.textSecondary, fontSize: 12),
              ),
              const Spacer(),
              Row(
                children: [
                  if (branch.averageRating > 0) ...[
                    Icon(Icons.star_rounded,
                        color: KemekemColors.goldBright, size: 14),
                    Text(' ${branch.averageRating.toStringAsFixed(1)}',
                        style: const TextStyle(fontSize: 12)),
                    const SizedBox(width: 8),
                  ],
                  Text('${branch.barberCount} barbers',
                      style: TextStyle(
                          fontSize: 11, color: KemekemColors.textMuted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
