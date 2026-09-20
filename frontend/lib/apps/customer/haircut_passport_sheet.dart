import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/models/models.dart';
import '../../core/services/api/customer_api.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';

/// Haircut passport: style profile, AI matches and the visit history with photos.
Future<void> showHaircutPassportSheet(BuildContext context, {required String customerId}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: KemekemColors.surfaceElevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(KemekemRadii.xl))),
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.95,
      minChildSize: 0.35,
      builder: (_, scrollController) =>
          _HaircutPassportSheet(customerId: customerId, scrollController: scrollController),
    ),
  );
}

class _HaircutPassportSheet extends StatefulWidget {
  final String customerId;
  final ScrollController scrollController;

  const _HaircutPassportSheet({required this.customerId, required this.scrollController});

  @override
  State<_HaircutPassportSheet> createState() => _HaircutPassportSheetState();
}

class _HaircutPassportSheetState extends State<_HaircutPassportSheet> {
  CustomerPassport? _passport;
  List<HaircutHistoryItem> _history = const [];
  bool _loading = true;
  bool _uploading = false;
  bool _savingNote = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    final results = await Future.wait<dynamic>([
      ApiService.getCustomerPassport(widget.customerId),
      ApiService.getHaircutHistory(widget.customerId),
    ]);
    if (!mounted) return;
    setState(() {
      _passport = results[0] as CustomerPassport?;
      _history = results[1] as List<HaircutHistoryItem>;
      _loading = false;
    });
  }

  Future<void> _addPhoto() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final bytes = picked?.files.single.bytes;
    if (picked == null || bytes == null || !mounted) return;

    setState(() => _uploading = true);
    final url = await CustomerApi.uploadCustomerHaircutPhoto(
      customerId: widget.customerId,
      fileBytes: bytes,
      fileName: picked.files.single.name,
    );
    if (!mounted) return;
    setState(() => _uploading = false);

    if (url != null) {
      showKemekemToast(context, title: 'Photo added', message: 'Your passport has been updated.');
      await _load(silent: true);
    } else {
      showKemekemToast(context, title: 'Upload failed', message: UserMessages.genericFailure, isError: true);
    }
  }

  Future<void> _editStyleNote() async {
    final controller = TextEditingController(text: _passport?.preferredStyle ?? '');
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KemekemColors.surfaceElevated,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Your style note', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'e.g. Low fade, keep the top long',
            helperText: 'Shown to your barber before every cut',
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            style: TextButton.styleFrom(minimumSize: const Size(88, 44)),
            child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            style: FilledButton.styleFrom(
              backgroundColor: KemekemColors.goldBright,
              foregroundColor: Colors.black,
              minimumSize: const Size(96, 44),
            ),
            child: const Text('Save', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;

    setState(() => _savingNote = true);
    final updated = await ApiService.updateCustomerPassport(customerId: widget.customerId, preferredStyle: note);
    if (!mounted) return;
    setState(() {
      _savingNote = false;
      if (updated != null) _passport = updated;
    });
    if (updated == null) {
      showKemekemToast(context, title: "Couldn't save", message: UserMessages.genericFailure, isError: true);
    } else {
      showKemekemToast(context, title: 'Saved', message: 'Your style note is on your passport.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(color: KemekemColors.border, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          Row(
            children: [
              Expanded(child: Text('Haircut passport', style: kemekemDisplay(context, size: 20))),
              TextButton.icon(
                onPressed: (_loading || _uploading) ? null : _addPhoto,
                style: TextButton.styleFrom(minimumSize: const Size(0, 44), foregroundColor: KemekemColors.goldBright),
                icon: _uploading
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: KemekemColors.goldBright))
                    : const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(_uploading ? 'Uploading…' : 'Add photo'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(child: _loading ? _buildSkeleton() : _buildContent(context)),
        ],
      ),
    );
  }

  Widget _buildSkeleton() {
    return ListView(
      controller: widget.scrollController,
      children: const [
        KShimmer(width: 220, height: 16, radius: 8),
        SizedBox(height: 12),
        KShimmer(width: double.infinity, height: 72, radius: 16),
        SizedBox(height: 20),
        KShimmer(width: double.infinity, height: 120, radius: 20),
        SizedBox(height: 12),
        KShimmer(width: double.infinity, height: 120, radius: 20),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    final passport = _passport;
    final traits = <String>[
      if (passport?.faceShape != null) 'Face: ${passport!.faceShape}',
      if (passport?.hairType != null) 'Hair: ${passport!.hairType}',
      if (passport?.maintenanceLevel != null) 'Maintain: ${passport!.maintenanceLevel}',
    ];
    final locale = Localizations.localeOf(context).toString();

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (traits.isNotEmpty)
          Text(traits.join(' · '), style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12)),
        const SizedBox(height: 10),
        _StyleNoteTile(
          note: passport?.preferredStyle,
          saving: _savingNote,
          onEdit: _editStyleNote,
        ),
        if (passport != null && passport.recommendations.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('AI STYLE MATCHES', style: kemekemLabel(color: KemekemColors.goldBright)),
          const SizedBox(height: 8),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: passport.recommendations.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final r = passport.recommendations[i];
                return KFadeSlideIn(
                  index: i,
                  child: Container(
                    width: 180,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: KemekemColors.goldBright.withValues(alpha: 0.4)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${r.styleName} · ${r.matchPercentage}%',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                        Text(r.reasons.isNotEmpty ? r.reasons.first : r.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: KemekemColors.textMuted)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text('VISIT HISTORY', style: kemekemLabel(color: KemekemColors.textMuted)),
        const SizedBox(height: 8),
        if (_history.isEmpty)
          KEmptyState(
            icon: Icons.content_cut_rounded,
            title: 'No haircuts on record yet',
            description:
                'After your first visit, your barber\'s notes and photos will appear here so every cut matches the last.',
            actionLabel: _uploading ? null : 'Add a photo',
            onAction: _uploading ? null : _addPhoto,
          )
        else
          ..._history.asMap().entries.map(
              (entry) => KFadeSlideIn(index: entry.key, child: _HistoryCard(item: entry.value, locale: locale))),
      ],
    );
  }
}

class _StyleNoteTile extends StatelessWidget {
  final String? note;
  final bool saving;
  final VoidCallback onEdit;

  const _StyleNoteTile({required this.note, required this.saving, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final hasNote = note != null && note!.trim().isNotEmpty;
    return Material(
      color: KemekemColors.bg,
      borderRadius: BorderRadius.circular(KemekemRadii.sm),
      child: InkWell(
        onTap: saving ? null : onEdit,
        borderRadius: BorderRadius.circular(KemekemRadii.sm),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(KemekemRadii.sm),
            border: Border.all(color: KemekemColors.border),
          ),
          child: Row(
            children: [
              Icon(Icons.sticky_note_2_outlined, color: KemekemColors.goldBright, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('STYLE NOTE', style: kemekemLabel(color: KemekemColors.textMuted, size: 10)),
                    const SizedBox(height: 2),
                    Text(
                      hasNote ? note!.trim() : 'Tell your barber how you like it',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: hasNote ? KemekemColors.textPrimary : KemekemColors.textMuted,
                        fontSize: 13,
                        fontWeight: hasNote ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (saving)
                SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: KemekemColors.goldBright))
              else
                Icon(hasNote ? Icons.edit_outlined : Icons.add_rounded, color: KemekemColors.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final HaircutHistoryItem item;
  final String locale;

  const _HistoryCard({required this.item, required this.locale});

  @override
  Widget build(BuildContext context) {
    final created = DateTime.tryParse(item.createdAt)?.toLocal();
    final when = created != null ? DateFormat('MMM d, yyyy', locale).format(created) : null;
    final details = [
      if (item.guardSides.isNotEmpty) 'Sides: ${item.guardSides}',
      if (item.neckline.isNotEmpty) 'Neckline: ${item.neckline}',
      if (item.beardNotes.isNotEmpty) item.beardNotes,
    ].join(' • ');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: KemekemColors.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(KemekemRadii.md),
        side: BorderSide(color: KemekemColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: Text(item.serviceName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold))),
                if (when != null) Text(when, style: TextStyle(color: KemekemColors.textMuted, fontSize: 11)),
              ],
            ),
            if (item.barberName != null && item.barberName!.isNotEmpty)
              Text('with ${item.barberName}', style: TextStyle(color: KemekemColors.textSecondary, fontSize: 12)),
            if (details.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(details, style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
              ),
            if (item.customNotes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(item.customNotes,
                    style:
                        TextStyle(color: KemekemColors.textSecondary, fontSize: 12, fontStyle: FontStyle.italic)),
              ),
            if (item.photoUrls.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 84,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: item.photoUrls.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      item.photoUrls[i],
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      loadingBuilder: (_, child, progress) {
                        if (progress == null) return child;
                        return const KShimmer(width: 84, height: 84, radius: 10);
                      },
                      errorBuilder: (_, __, ___) => Container(
                        width: 84,
                        height: 84,
                        color: KemekemColors.surfaceHover,
                        child: Icon(Icons.broken_image_outlined, color: KemekemColors.textMuted),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
