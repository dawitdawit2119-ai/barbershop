import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api/customer_api.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';

class CustomerHistoryPanel extends StatefulWidget {
  final String customerId;
  final String customerLabel;
  final String? barberId;

  const CustomerHistoryPanel({
    super.key,
    required this.customerId,
    required this.customerLabel,
    this.barberId,
  });

  @override
  State<CustomerHistoryPanel> createState() => _CustomerHistoryPanelState();
}

class _CustomerHistoryPanelState extends State<CustomerHistoryPanel> {
  List<HaircutHistoryItem> _history = [];
  CustomerPassport? _passport;
  HaircutHistoryItem? _lastCut;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant CustomerHistoryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.customerId != widget.customerId) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final results = await Future.wait([
      ApiService.getHaircutHistory(widget.customerId),
      ApiService.getCustomerPassport(widget.customerId),
      CustomerApi.getLastCut(widget.customerId),
    ]);
    if (!mounted) return;
    setState(() {
      _history = results[0] as List<HaircutHistoryItem>;
      _passport = results[1] as CustomerPassport?;
      _lastCut = results[2] as HaircutHistoryItem?;
      _loading = false;
    });
  }

  Future<void> _addQuickNote() async {
    final barberId = widget.barberId;
    if (barberId == null || barberId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Barber profile not linked')),
      );
      return;
    }
    final serviceCtrl = TextEditingController(text: 'Touch-up');
    final guardCtrl = TextEditingController(text: '#2');
    final neckCtrl = TextEditingController(text: 'Tapered');
    final notesCtrl = TextEditingController();
    String? photoUrl;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          backgroundColor: Colors.grey.shade900,
          title: const Text('Add haircut note'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: serviceCtrl, decoration: const InputDecoration(labelText: 'Service')),
                TextField(controller: guardCtrl, decoration: const InputDecoration(labelText: 'Guard')),
                TextField(controller: neckCtrl, decoration: const InputDecoration(labelText: 'Neckline')),
                TextField(controller: notesCtrl, decoration: const InputDecoration(labelText: 'Notes'), maxLines: 2),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
                    final url = await ApiService.uploadHaircutPhoto(
                      customerId: widget.customerId,
                      fileBytes: picked.files.first.bytes!,
                      fileName: picked.files.first.name,
                    );
                    setDialog(() => photoUrl = url);
                  },
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(photoUrl == null ? 'Attach photo' : 'Photo attached'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;

    final result = await ApiService.createHaircutHistory(
      customerId: widget.customerId,
      barberId: barberId,
      serviceName: serviceCtrl.text.trim().isEmpty ? 'Haircut' : serviceCtrl.text.trim(),
      guardSides: guardCtrl.text.trim(),
      neckline: neckCtrl.text.trim(),
      customNotes: notesCtrl.text.trim().isEmpty ? null : notesCtrl.text.trim(),
      photoUrls: photoUrl == null ? null : [photoUrl!],
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Note saved' : (result.error ?? 'Save failed'))),
    );
    if (result.isSuccess) {
      final item = result.data!;
      if (photoUrl != null && photoUrl!.isNotEmpty) {
        await ApiService.attachHaircutPhotos(historyId: item.id, photoUrls: [photoUrl!]);
      }
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('CLIENT CARD · ${widget.customerLabel}', style: kemekemLabel())),
            TextButton.icon(
              onPressed: _loading ? null : _addQuickNote,
              icon: const Icon(Icons.note_add_outlined, size: 16),
              label: const Text('Note'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const LinearProgressIndicator(color: KemekemColors.gold)
        else ...[
          if (_passport != null) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (_passport!.faceShape != null) _chip('Face', _passport!.faceShape!),
                if (_passport!.hairType != null) _chip('Hair', _passport!.hairType!),
                if (_passport!.preferredStyle != null) _chip('Style', _passport!.preferredStyle!),
                if (_passport!.maintenanceLevel != null) _chip('Maintain', _passport!.maintenanceLevel!),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (_lastCut != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: KemekemColors.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: KemekemColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('LAST CUT', style: kemekemLabel(color: KemekemColors.goldBright)),
                  const SizedBox(height: 4),
                  Text(_lastCut!.serviceName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    '${_lastCut!.guardSides} · ${_lastCut!.neckline}'
                    '${_lastCut!.beardNotes.isNotEmpty ? ' · ${_lastCut!.beardNotes}' : ''}',
                    style: const TextStyle(color: KemekemColors.textMuted, fontSize: 12),
                  ),
                  if (_lastCut!.photoUrls.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 56,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _lastCut!.photoUrls.length.clamp(0, 4),
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            _lastCut!.photoUrls[i],
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              width: 56,
                              height: 56,
                              color: Colors.black26,
                              child: const Icon(Icons.broken_image, size: 18),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (_history.isEmpty)
            const KEmptyState(
              icon: Icons.content_cut,
              title: 'No haircut history yet',
              description: 'Add a note after walk-ins or mid-day touch-ups.',
            )
          else
            ..._history.take(5).map(
                  (h) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: h.photoUrls.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(
                              h.photoUrls.first,
                              width: 40,
                              height: 40,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Icon(Icons.image_outlined),
                            ),
                          )
                        : const Icon(Icons.content_cut, color: KemekemColors.goldBright, size: 20),
                    title: Text(h.serviceName),
                    subtitle: Text('${h.guardSides} · ${h.neckline}'),
                    trailing: Text(h.createdAt.split('T').first, style: const TextStyle(fontSize: 11)),
                  ),
                ),
        ],
      ],
    );
  }

  Widget _chip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: KemekemColors.goldBright.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text('$label: $value', style: const TextStyle(fontSize: 11, color: KemekemColors.goldBright)),
    );
  }
}
