import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/queue_websocket_service.dart';

class AdminLiveShopTab extends StatefulWidget {
  const AdminLiveShopTab({super.key});

  @override
  State<AdminLiveShopTab> createState() => _AdminLiveShopTabState();
}

class _AdminLiveShopTabState extends State<AdminLiveShopTab> {
  LiveShopStatus? _liveShop;
  bool _loading = true;
  String? _error;
  bool _wsConnected = false;
  String? _loadedBranchId;
  final QueueWebSocketService _queueWs = QueueWebSocketService();

  @override
  void initState() {
    super.initState();
    _queueWs.onQueueUpdate = (queue) {
      if (!mounted || _liveShop == null) return;
      setState(() => _liveShop = _liveShop!.copyWith(queue: queue));
    };
    _queueWs.onConnectionChanged = (connected) {
      if (mounted) setState(() => _wsConnected = connected);
    };
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final branchId = context.watch<AppBranchState>().selectedBranchId;
    if (_loadedBranchId == branchId) return;
    _loadedBranchId = branchId;
    _queueWs.disconnect();
    _queueWs.connect(branchId);
    _load();
  }

  @override
  void dispose() {
    _queueWs.disconnect();
    super.dispose();
  }

  Future<void> _load() async {
    final branchId = context.read<AppBranchState>().selectedBranchId;
    setState(() {
      _loading = true;
      _error = null;
    });
    final liveShop = await ApiService.getLiveShopStatus(branchId);
    if (!mounted) return;
    setState(() {
      _liveShop = liveShop;
      _loading = false;
      if (liveShop == null) {
        _error = 'Live shop data unavailable';
      }
    });
  }

  Future<void> _updateQueueStatus(String queueId, String status) async {
    final result = await ApiService.updateQueueStatus(queueId, status);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Queue updated to $status' : (result.error ?? 'Failed to update queue'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }
    if (_error != null && _liveShop == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    final liveShop = _liveShop;
    if (liveShop == null) {
      return const Center(child: Text('Live shop data unavailable', style: TextStyle(color: Colors.grey)));
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${liveShop.branchName.toUpperCase()} - LIVE CHAIR MATRIX',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${liveShop.activeChairs}/${liveShop.totalChairs} chairs busy • ${liveShop.todayRevenueEtb.toStringAsFixed(0)} ETB today',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
                Icon(Icons.circle, color: _wsConnected ? Colors.green : Colors.orange, size: 10),
                const SizedBox(width: 4),
                Text(
                  _wsConnected ? 'Live queue' : 'Polling',
                  style: TextStyle(color: _wsConnected ? Colors.green : Colors.orange, fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 1.3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: liveShop.barbers.map((barber) {
                final isCutting = barber.currentStatus == 'CUTTING';
                final isAvailable = barber.currentStatus == 'AVAILABLE';
                final color = isCutting ? Colors.green : (isAvailable ? Colors.blue : Colors.grey);

                return _buildChairCard(
                  barber.name,
                  isCutting ? 'Cutting: ${barber.currentCustomerName ?? "Customer"}' : barber.currentStatus,
                  isCutting ? 'In progress' : (isAvailable ? 'Ready for next customer' : 'Off duty'),
                  color,
                );
              }).toList(),
            ),
            if (liveShop.queue.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text('QUEUE', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber)),
              const SizedBox(height: 8),
              ...liveShop.queue.map(
                (q) => ListTile(
                  leading: CircleAvatar(child: Text('${q.queueNumber}')),
                  title: Text(q.customerName),
                  subtitle: Text('${q.status} • ${q.customerPhone}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('~${q.estimatedWaitMinutes} min', style: const TextStyle(fontSize: 12)),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert, size: 20),
                        onSelected: (status) => _updateQueueStatus(q.id, status),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'NOTIFIED', child: Text('Notify customer')),
                          PopupMenuItem(value: 'IN_CHAIR', child: Text('Seat in chair')),
                          PopupMenuItem(value: 'COMPLETED', child: Text('Complete')),
                          PopupMenuItem(value: 'CANCELLED', child: Text('Cancel')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChairCard(String chairTitle, String statusText, String subText, Color color) {
    return Card(
      color: color.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: color, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(chairTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 6),
            Text(statusText, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 4),
            Text(subText, style: const TextStyle(color: Colors.grey, fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
