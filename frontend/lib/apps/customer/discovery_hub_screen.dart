import 'package:flutter/material.dart';
import '../../core/theme/kemekem_theme.dart';
import 'discovery_map_screen.dart';
import 'discovery_search_screen.dart';

/// Unified discovery entry: map-first or list search.
class DiscoveryHubScreen extends StatefulWidget {
  final int initialTab;

  const DiscoveryHubScreen({super.key, this.initialTab = 0});

  @override
  State<DiscoveryHubScreen> createState() => _DiscoveryHubScreenState();
}

class _DiscoveryHubScreenState extends State<DiscoveryHubScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KemekemColors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('Find a shop'),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: KemekemColors.goldBright,
          labelColor: KemekemColors.goldBright,
          unselectedLabelColor: KemekemColors.textMuted,
          tabs: const [
            Tab(icon: Icon(Icons.map_rounded), text: 'Map'),
            Tab(icon: Icon(Icons.search_rounded), text: 'Search'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: const [
          DiscoveryMapScreen(embedded: true),
          DiscoverySearchScreen(embedded: true),
        ],
      ),
    );
  }
}
