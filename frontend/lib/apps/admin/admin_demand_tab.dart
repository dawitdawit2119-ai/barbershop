import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api/admin_api.dart';

class AdminDemandTab extends StatefulWidget {
  const AdminDemandTab({super.key});

  @override
  State<AdminDemandTab> createState() => _AdminDemandTabState();
}

class _AdminDemandTabState extends State<AdminDemandTab> {
  DemandForecastDto? _forecast;
  bool _loading = true;
  int _lookback = 28;

  static const _hours = [8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20];
  static const _days = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final forecast = await AdminApi.getDemandForecast(lookbackDays: _lookback);
    if (!mounted) return;
    setState(() {
      _forecast = forecast;
      _loading = false;
    });
  }

  Color _cellColor(double intensity) {
    if (intensity <= 0) return Colors.grey.shade900;
    if (intensity < 0.35) return Colors.teal.shade900;
    if (intensity < 0.7) return Colors.amber.shade900;
    return Colors.red.shade900;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Colors.amber));
    }

    final forecast = _forecast;
    if (forecast == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('Demand forecast unavailable', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: _load, child: const Text('Retry')),
          ],
        ),
      );
    }

    final cellMap = {
      for (final c in forecast.heatmap) '${c.dayOfWeek}-${c.hour}': c,
    };

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Last ${_lookback}d · ${forecast.totalBookings} bookings',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              DropdownButton<int>(
                value: _lookback,
                dropdownColor: Colors.grey.shade900,
                items: const [
                  DropdownMenuItem(value: 14, child: Text('14 days')),
                  DropdownMenuItem(value: 28, child: Text('28 days')),
                  DropdownMenuItem(value: 60, child: Text('60 days')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _lookback = v);
                  _load();
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text('Weekly heatmap', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 36,
              dataRowMinHeight: 32,
              dataRowMaxHeight: 40,
              columnSpacing: 8,
              columns: [
                const DataColumn(label: Text('Day')),
                ..._hours.map((h) => DataColumn(label: Text('$h'))),
              ],
              rows: List.generate(7, (dow) {
                return DataRow(
                  cells: [
                    DataCell(Text(_days[dow].substring(0, 3))),
                    ..._hours.map((hour) {
                      final cell = cellMap['$dow-$hour'];
                      final bookings = cell?.bookings ?? 0;
                      final intensity = cell?.intensity ?? 0;
                      return DataCell(
                        Container(
                          width: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _cellColor(intensity),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            bookings == 0 ? '·' : '$bookings',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      );
                    }),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Peak windows', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (forecast.peakWindows.isEmpty)
            const Text('Not enough history yet.', style: TextStyle(color: Colors.grey))
          else
            ...forecast.peakWindows.map(
              (p) => Card(
                color: Colors.grey.shade900,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${p.dayLabel} ${p.hour}:00'),
                  subtitle: Text(p.recommendation),
                  trailing: Text('${p.bookings}', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          const SizedBox(height: 12),
          const Text('Quiet windows', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...forecast.quietWindows.map(
            (p) => Card(
              color: Colors.grey.shade900,
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text('${p.dayLabel} ${p.hour}:00'),
                subtitle: Text(p.recommendation),
                trailing: Text('${p.bookings}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
