import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';

Future<bool?> showReviewSheet(BuildContext context, AppointmentSummary appointment) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    backgroundColor: KemekemColors.surfaceElevated,
    builder: (ctx) => _ReviewSheet(appointment: appointment),
  );
}

class _ReviewSheet extends StatefulWidget {
  final AppointmentSummary appointment;

  const _ReviewSheet({required this.appointment});

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _haircutRating = 5;
  int _cleanlinessRating = 5;
  int _waitRating = 5;
  final _commentController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);

    final review = await ApiService.submitReview(
      appointmentId: widget.appointment.id,
      haircutRating: _haircutRating,
      cleanlinessRating: _cleanlinessRating,
      waitTimeRating: _waitRating,
      comment: _commentController.text.trim().isEmpty ? null : _commentController.text.trim(),
    );

    if (!mounted) return;

    setState(() => _submitting = false);

    if (review == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not submit review')),
      );
      return;
    }

    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rate Your Visit',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.appointment.serviceName} with ${widget.appointment.barberName ?? "your barber"}',
            style: const TextStyle(color: Colors.grey, fontSize: 13),
          ),
          const SizedBox(height: 20),
          _ratingRow('Haircut quality', _haircutRating, (v) => setState(() => _haircutRating = v)),
          _ratingRow('Cleanliness', _cleanlinessRating, (v) => setState(() => _cleanlinessRating = v)),
          _ratingRow('Wait time', _waitRating, (v) => setState(() => _waitRating = v)),
          const SizedBox(height: 12),
          TextField(
            controller: _commentController,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: 'Comment (optional)',
              labelStyle: TextStyle(color: KemekemColors.goldBright),
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: KemekemColors.goldBright,
              foregroundColor: Colors.black,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('SUBMIT REVIEW', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _ratingRow(String label, int value, ValueChanged<int> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: KemekemColors.textSecondary)),
          ),
          Semantics(
            label: '$label rating, $value out of 5 stars',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(5, (index) {
                final star = index + 1;
                return IconButton(
                  tooltip: '$star star${star == 1 ? '' : 's'}',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                  icon: Icon(
                    star <= value ? Icons.star : Icons.star_border,
                    color: KemekemColors.goldBright,
                    size: 28,
                  ),
                  onPressed: () => onChanged(star),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
