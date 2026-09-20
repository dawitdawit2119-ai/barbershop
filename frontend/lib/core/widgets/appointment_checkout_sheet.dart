import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/offline_cache_service.dart';
import '../theme/kemekem_theme.dart';
import '../utils/money.dart';
import '../utils/user_messages.dart';

/// What happened when the checkout sheet closed.
enum CheckoutOutcome {
  /// Server confirmed the completion; [CheckoutSheetResult.result] is populated.
  completed,

  /// No connectivity; the completion was queued for idempotent replay.
  queuedOffline,

  /// User dismissed the sheet without completing.
  cancelled,
}

class CheckoutSheetResult {
  final CheckoutOutcome outcome;
  final CompleteServiceResult? result;
  final String? operationId;

  const CheckoutSheetResult(this.outcome, {this.result, this.operationId});

  bool get isCompleted => outcome == CheckoutOutcome.completed;
  bool get isQueued => outcome == CheckoutOutcome.queuedOffline;
  bool get didSomething => outcome != CheckoutOutcome.cancelled;
}

/// Shared appointment checkout used by barber workspace and front desk.
/// Supports optional split tender (cash + mobile money).
///
/// The request runs *inside* the sheet with a loading state: on success the sheet pops with
/// the result, on a server rejection the error is shown inline and the form is preserved, and
/// on a transport failure (offline) the action is queued when [queueOfflineOnFailure] is set.
Future<CheckoutSheetResult> showAppointmentCheckoutSheet(
  BuildContext context,
  AppointmentSummary appt, {
  bool queueOfflineOnFailure = false,
}) async {
  final result = await showModalBottomSheet<CheckoutSheetResult>(
    context: context,
    isScrollControlled: true,
    isDismissible: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    backgroundColor: KemekemColors.surfaceElevated,
    builder: (_) => _CheckoutSheet(appt: appt, queueOfflineOnFailure: queueOfflineOnFailure),
  );
  return result ?? const CheckoutSheetResult(CheckoutOutcome.cancelled);
}

class _CheckoutSheet extends StatefulWidget {
  final AppointmentSummary appt;
  final bool queueOfflineOnFailure;

  const _CheckoutSheet({required this.appt, required this.queueOfflineOnFailure});

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  String paymentMethod = 'CASH';
  bool splitTender = false;
  double cashAmount = 0;
  double mobileAmount = 0;
  String mobileMethod = 'TELEBIRR';
  double tip = 0;
  int loyaltyPoints = 0;
  bool uploading = false;
  bool submitting = false;
  String? error;

  // Passport fields start empty so nothing is written to the customer's history unless the
  // barber actually recorded it (previous defaults silently saved "#2 / Tapered" for everyone).
  final guardController = TextEditingController();
  final necklineController = TextEditingController();
  final beardController = TextEditingController();
  final photoUrlController = TextEditingController();

  AppointmentSummary get appt => widget.appt;

  double get loyaltyDiscount => (loyaltyPoints ~/ 100) * 50.0;
  double get total => (appt.servicePriceEtb + tip - loyaltyDiscount).clamp(0, double.infinity).toDouble();
  double get splitSum => cashAmount + mobileAmount;
  bool get splitOk => !splitTender || (splitSum - total).abs() < 0.5;

  @override
  void dispose() {
    guardController.dispose();
    necklineController.dispose();
    beardController.dispose();
    photoUrlController.dispose();
    super.dispose();
  }

  void _rebalanceSplit() {
    cashAmount = (total / 2).floorToDouble();
    mobileAmount = total - cashAmount;
  }

  Future<void> _pickPhoto() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (picked == null || picked.files.isEmpty || picked.files.first.bytes == null) return;
    setState(() => uploading = true);
    final url = await ApiService.uploadHaircutPhoto(
      customerId: appt.customerId,
      fileBytes: picked.files.first.bytes!,
      fileName: picked.files.first.name,
    );
    if (!mounted) return;
    setState(() {
      uploading = false;
      if (url != null) {
        photoUrlController.text = url;
      } else {
        error = "Photo upload didn't go through. You can still complete the checkout.";
      }
    });
  }

  Future<void> _submit() async {
    if (submitting || !splitOk) return;
    setState(() {
      submitting = true;
      error = null;
    });

    // Snapshot everything before any await so the values survive a dispose.
    final tenders = splitTender
        ? [
            if (cashAmount > 0) {'method': 'CASH', 'amount': cashAmount},
            if (mobileAmount > 0) {'method': mobileMethod, 'amount': mobileAmount},
          ]
        : null;
    final method = splitTender ? 'SPLIT' : paymentMethod;
    final guard = guardController.text.trim();
    final neckline = necklineController.text.trim();
    final beard = beardController.text.trim();
    final photoUrl = photoUrlController.text.trim();
    final tipValue = tip;
    final points = loyaltyPoints;
    final discount = loyaltyDiscount;

    final result = await ApiService.completeAppointmentResult(
      appointmentId: appt.id,
      paymentMethod: method,
      tip: tipValue,
      guardSides: guard.isNotEmpty ? guard : null,
      neckline: neckline.isNotEmpty ? neckline : null,
      beardNotes: beard.isNotEmpty ? beard : null,
      customNotes: appt.notes,
      loyaltyPointsToRedeem: points,
      photoUrl: photoUrl.isNotEmpty ? photoUrl : null,
      tenders: tenders,
    );

    if (!mounted) return;

    if (result.isSuccess && result.data != null) {
      final data = result.data!;
      if (data.haircutHistoryId != null && photoUrl.isNotEmpty) {
        await ApiService.attachHaircutPhotos(historyId: data.haircutHistoryId!, photoUrls: [photoUrl]);
      }
      if (!mounted) return;
      Navigator.of(context).pop(CheckoutSheetResult(CheckoutOutcome.completed, result: data));
      return;
    }

    if (result.isNetworkError && widget.queueOfflineOnFailure) {
      final operationId = await OfflineCacheService.enqueueSync({
        'type': 'complete_service',
        'appointmentId': appt.id,
        'paymentMethod': method,
        'tip': tipValue,
        'discount': discount,
        'loyaltyPointsToRedeem': points,
        if (guard.isNotEmpty) 'guardSides': guard,
        if (neckline.isNotEmpty) 'neckline': neckline,
        if (beard.isNotEmpty) 'beardNotes': beard,
        'customNotes': appt.notes,
        if (tenders != null) 'tenders': tenders,
      });
      if (!mounted) return;
      Navigator.of(context).pop(CheckoutSheetResult(CheckoutOutcome.queuedOffline, operationId: operationId));
      return;
    }

    // Server rejected or offline without queueing: keep the form so nothing is lost.
    setState(() {
      submitting = false;
      error = result.isNetworkError
          ? UserMessages.cannotConnect
          : UserMessages.friendly(result.error, fallback: "Checkout couldn't be completed. Please try again.");
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!splitTender && cashAmount == 0 && mobileAmount == 0) {
      cashAmount = total;
    }

    return PopScope(
      canPop: !submitting,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text('Checkout',
                        style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 18)),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: submitting ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white54),
                  ),
                ],
              ),
              Text('${appt.customerName} · ${appt.serviceName}',
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Split tender', style: TextStyle(color: Colors.white70, fontSize: 14)),
                subtitle: const Text('Cash + Telebirr / CBE', style: TextStyle(color: Colors.white38, fontSize: 12)),
                value: splitTender,
                activeThumbColor: KemekemColors.goldBright,
                onChanged: submitting
                    ? null
                    : (v) => setState(() {
                          splitTender = v;
                          if (v) {
                            _rebalanceSplit();
                          } else {
                            paymentMethod = 'CASH';
                            cashAmount = total;
                            mobileAmount = 0;
                          }
                        }),
              ),
              if (!splitTender)
                _chipRow('Payment', ['CASH', 'TELEBIRR', 'CBE_BIRR', 'CHAPA'], paymentMethod,
                    (v) => setState(() => paymentMethod = v))
              else ...[
                _chipRow('Mobile rail', ['TELEBIRR', 'CBE_BIRR'], mobileMethod, (v) => setState(() => mobileMethod = v)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('cash-${total.toStringAsFixed(0)}'),
                        initialValue: cashAmount.toStringAsFixed(0),
                        style: const TextStyle(color: Colors.white),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _fieldDeco('Cash ETB'),
                        onChanged: (v) => setState(() {
                          cashAmount = parseEtb(v) ?? 0;
                          mobileAmount = (total - cashAmount).clamp(0, total);
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('mobile-${total.toStringAsFixed(0)}'),
                        initialValue: mobileAmount.toStringAsFixed(0),
                        style: const TextStyle(color: Colors.white),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: _fieldDeco('Mobile ETB'),
                        onChanged: (v) => setState(() {
                          mobileAmount = parseEtb(v) ?? 0;
                          cashAmount = (total - mobileAmount).clamp(0, total);
                        }),
                      ),
                    ),
                  ],
                ),
                if (!splitOk)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Split must add up to ${formatEtb(total)}',
                        style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                  ),
              ],
              const SizedBox(height: 12),
              _amountRow('Tip', [0, 50, 100], tip, (v) => setState(() {
                    tip = v;
                    if (splitTender) _rebalanceSplit();
                  })),
              const SizedBox(height: 12),
              _intRow('Loyalty points', [0, 100, 200], loyaltyPoints, (v) => setState(() {
                    loyaltyPoints = v;
                    if (splitTender) _rebalanceSplit();
                  })),
              const SizedBox(height: 12),
              const Text('Haircut passport (optional)', style: TextStyle(color: Colors.white54, fontSize: 13)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: guardController,
                      textCapitalization: TextCapitalization.none,
                      decoration: _fieldDeco('Guard', hint: 'e.g. #2'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: necklineController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: _fieldDeco('Neckline', hint: 'e.g. Tapered'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: beardController,
                textCapitalization: TextCapitalization.sentences,
                decoration: _fieldDeco('Beard notes'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: photoUrlController,
                readOnly: true,
                decoration: _fieldDeco('Haircut photo').copyWith(
                  hintText: photoUrlController.text.isEmpty ? 'Tap the upload icon to add a photo' : null,
                  suffixIcon: IconButton(
                    tooltip: 'Upload photo',
                    icon: uploading
                        ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(photoUrlController.text.isEmpty ? Icons.add_a_photo_outlined : Icons.check_circle,
                            color: KemekemColors.goldBright),
                    onPressed: uploading || submitting ? null : _pickPhoto,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    _totalRow('Service', formatEtb(appt.servicePriceEtb)),
                    if (loyaltyDiscount > 0)
                      _totalRow('Loyalty', '−${formatEtb(loyaltyDiscount)}', color: KemekemColors.success),
                    if (tip > 0) _totalRow('Tip', '+${formatEtb(tip)}'),
                    const Divider(color: Colors.white12),
                    _totalRow('Total', formatEtb(total), bold: true),
                  ],
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: KemekemColors.error.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: KemekemColors.error.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, color: KemekemColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(error!, style: const TextStyle(color: Colors.white, fontSize: 13))),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: KemekemColors.goldBright,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: KemekemColors.goldBright.withValues(alpha: 0.4),
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: (!splitOk || submitting || uploading) ? null : _submit,
                child: submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black),
                      )
                    : Text('Complete · ${formatEtb(total)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration _fieldDeco(String label, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
      hintStyle: const TextStyle(color: Colors.white24, fontSize: 13),
      filled: true,
      fillColor: Colors.black26,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    );

Widget _chipRow(String title, List<String> options, String selected, ValueChanged<String> onSelect) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: options
            .map((o) => ChoiceChip(
                  label: Text(o.replaceAll('_', ' '),
                      style: TextStyle(fontSize: 12, color: selected == o ? Colors.black : Colors.white)),
                  selected: selected == o,
                  selectedColor: KemekemColors.goldBright,
                  onSelected: (_) => onSelect(o),
                ))
            .toList(),
      ),
    ],
  );
}

Widget _amountRow(String title, List<double> options, double selected, ValueChanged<double> onSelect) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: options
            .map((o) => ChoiceChip(
                  label: Text(o == 0 ? 'None' : formatEtb(o),
                      style: TextStyle(fontSize: 12, color: selected == o ? Colors.black : Colors.white)),
                  selected: selected == o,
                  selectedColor: KemekemColors.goldBright,
                  onSelected: (_) => onSelect(o),
                ))
            .toList(),
      ),
    ],
  );
}

Widget _intRow(String title, List<int> options, int selected, ValueChanged<int> onSelect) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(color: Colors.white54, fontSize: 13)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: options
            .map((o) => ChoiceChip(
                  label: Text(o == 0 ? 'None' : '$o pts',
                      style: TextStyle(fontSize: 12, color: selected == o ? Colors.black : Colors.white)),
                  selected: selected == o,
                  selectedColor: KemekemColors.goldBright,
                  onSelected: (_) => onSelect(o),
                ))
            .toList(),
      ),
    ],
  );
}

Widget _totalRow(String label, String value, {bool bold = false, Color? color}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.white54, fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        Text(value, style: TextStyle(color: color ?? Colors.white, fontWeight: bold ? FontWeight.bold : FontWeight.w600)),
      ],
    ),
  );
}
