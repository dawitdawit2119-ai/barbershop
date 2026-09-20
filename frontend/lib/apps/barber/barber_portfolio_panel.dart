import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/widgets/empty_state.dart';

class BarberPortfolioPanel extends StatefulWidget {
  const BarberPortfolioPanel({super.key});

  @override
  State<BarberPortfolioPanel> createState() => _BarberPortfolioPanelState();
}

class _BarberPortfolioPanelState extends State<BarberPortfolioPanel> {
  List<Map<String, String>> _photos = [];
  bool _loading = true;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final photos = await ApiService.listMyPortfolio();
    if (!mounted) return;
    setState(() {
      _photos = photos;
      _loading = false;
    });
  }

  Future<void> _upload() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
    setState(() => _uploading = true);
    final result = await ApiService.uploadMyPortfolioPhoto(
      fileBytes: picked.files.first.bytes!,
      fileName: picked.files.first.name,
    );
    if (!mounted) return;
    setState(() => _uploading = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result != null ? 'Portfolio photo added' : 'Upload failed')),
    );
    if (result != null) _load();
  }

  Future<void> _delete(String objectKey) async {
    final result = await ApiService.deleteMyPortfolioPhoto(objectKey);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.isSuccess ? 'Removed' : (result.error ?? 'Delete failed'))),
    );
    if (result.isSuccess) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('PORTFOLIO', style: kemekemLabel(color: KemekemColors.goldBright)),
            const Spacer(),
            TextButton.icon(
              onPressed: _uploading ? null : _upload,
              icon: _uploading
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.add_a_photo_outlined, size: 16),
              label: const Text('Add look'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const LinearProgressIndicator(color: KemekemColors.gold)
        else if (_photos.isEmpty)
          const SizedBox(
            height: 160,
            child: KEmptyState(
              icon: Icons.photo_library_outlined,
              title: 'No portfolio looks yet',
              description: 'Upload finished cuts so clients can browse your style.',
            ),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _photos.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.85,
            ),
            itemBuilder: (_, i) {
              final photo = _photos[i];
              final url = photo['url'] ?? '';
              return ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (url.isNotEmpty)
                      Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) {
                        return Container(color: KemekemColors.surfaceElevated, child: const Icon(Icons.broken_image));
                      })
                    else
                      Container(color: KemekemColors.surfaceElevated),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.black54,
                        shape: const CircleBorder(),
                        child: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.white, size: 18),
                          onPressed: () => _delete(photo['objectKey'] ?? ''),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
