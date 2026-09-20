import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/offline_cache_service.dart';

/// Shared appointment checkout used by barber workspace and front desk.
/// Supports optional split tender (cash + mobile money).
Future<bool> showAppointmentCheckoutSheet(
  BuildContext context,
  AppointmentSummary appt, {
  bool queueOfflineOnFailure = false,
}) async {
  String paymentMethod = 'CASH';
  bool splitTender = false;
  double cashAmount = 0;
  double mobileAmount = 0;
  String mobileMethod = 'TELEBIRR';
  double tip = 0;
  int loyaltyPoints = 0;
  final guardController = TextEditingController(text: '#2');
  final necklineController = TextEditingController(text: 'Tapered');
  final beardController = TextEditingController();
  final photoUrlController = TextEditingController();
  bool uploading = false;
  var completed = false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    backgroundColor: const Color(0xFF1A1A1D),
    builder: (ctx) => StatefulBuilder(
      builder: (context, setModalState) {
        final loyaltyDiscount = (loyaltyPoints ~/ 100) * 50.0;
        final total = (appt.servicePriceEtb + tip - loyaltyDiscount).clamp(0, double.infinity).toDouble();
        if (!splitTender && cashAmount == 0 && mobileAmount == 0) {
          cashAmount = total;
        }
        final splitSum = cashAmount + mobileAmount;
        final splitOk = !splitTender || (splitSum - total).abs() < 0.5;

        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(context).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Checkout', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 18)),
                const SizedBox(height: 4),
                Text('${appt.customerName} · ${appt.serviceName}', style: const TextStyle(color: Colors.white70, fontSize: 14)),
                const SizedBox(height: 16),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Split tender', style: TextStyle(color: Colors.white70, fontSize: 14)),
                  subtitle: const Text('Cash + Telebirr / CBE', style: TextStyle(color: Colors.white38, fontSize: 12)),
                  value: splitTender,
                  activeThumbColor: Colors.amber,
                  onChanged: (v) => setModalState(() {
                    splitTender = v;
                    if (v) {
                      cashAmount = (total / 2).floorToDouble();
                      mobileAmount = total - cashAmount;
                    } else {
                      paymentMethod = 'CASH';
                    }
                  }),
                ),
                if (!splitTender)
                  _chipRow('Payment', ['CASH', 'TELEBIRR', 'CBE_BIRR', 'CHAPA'], paymentMethod, (v) => setModalState(() => paymentMethod = v))
                else ...[
                  _chipRow('Mobile rail', ['TELEBIRR', 'CBE_BIRR'], mobileMethod, (v) => setModalState(() => mobileMethod = v)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue: cashAmount.toStringAsFixed(0),
                          style: const TextStyle(color: Colors.white),
                          keyboardType: TextInputType.number,
                          decoration: _fieldDeco('Cash ETB'),
                          onChanged: (v) => setModalState(() {
                            cashAmount = double.tryParse(v) ?? 0;
                            mobileAmount = (total - cashAmount).clamp(0, total);
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          initialValue: mobileAmount.toStringAsFixed(0),
                          style: const TextStyle(color: Colors.white),
                          keyboardType: TextInputType.number,
                          decoration: _fieldDeco('Mobile ETB'),
                          onChanged: (v) => setModalState(() {
                            mobileAmount = double.tryParse(v) ?? 0;
                            cashAmount = (total - mobileAmount).clamp(0, total);
                          }),
                        ),
                      ),
                    ],
                  ),
                  if (!splitOk)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text('Split must equal total', style: TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ),
                ],
                const SizedBox(height: 12),
                _amountRow('Tip', [0, 50, 100], tip, (v) => setModalState(() {
                      tip = v;
                      if (splitTender) {
                        final t = (appt.servicePriceEtb + tip - loyaltyDiscount).clamp(0, double.infinity).toDouble();
                        cashAmount = (t / 2).floorToDouble();
                        mobileAmount = t - cashAmount;
                      }
                    })),
                const SizedBox(height: 12),
                _intRow('Loyalty', [0, 100, 200], loyaltyPoints, (v) => setModalState(() => loyaltyPoints = v)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: TextField(controller: guardController, decoration: _fieldDeco('Guard'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: necklineController, decoration: _fieldDeco('Neckline'))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: beardController, decoration: _fieldDeco('Beard notes (optional)')),
                const SizedBox(height: 12),
                TextField(
                  controller: photoUrlController,
                  decoration: _fieldDeco('Haircut photo (optional)').copyWith(
                    suffixIcon: IconButton(
                      icon: uploading
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.upload, color: Colors.amber),
                      onPressed: uploading
                          ? null
                          : () async {
                              final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
                              if (result == null || result.files.isEmpty || result.files.first.bytes == null) return;
                              setModalState(() => uploading = true);
                              final url = await ApiService.uploadHaircutPhoto(
                                customerId: appt.customerId,
                                fileBytes: result.files.first.bytes!,
                                fileName: result.files.first.name,
                              );
                              setModalState(() {
                                uploading = false;
                                if (url != null) photoUrlController.text = url;
                              });
                            },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      _totalRow('Service', '${appt.servicePriceEtb.toStringAsFixed(0)} ETB'),
                      if (loyaltyDiscount > 0) _totalRow('Loyalty', '−${loyaltyDiscount.toStringAsFixed(0)} ETB', color: Colors.greenAccent),
                      if (tip > 0) _totalRow('Tip', '+${tip.toStringAsFixed(0)} ETB'),
                      const Divider(color: Colors.white12),
                      _totalRow('Total', '${total.toStringAsFixed(0)} ETB', bold: true),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber,
                    foregroundColor: Colors.black,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: !splitOk
                      ? null
                      : () async {
                          final tenders = splitTender
                              ? [
                                  if (cashAmount > 0) {'method': 'CASH', 'amount': cashAmount},
                                  if (mobileAmount > 0) {'method': mobileMethod, 'amount': mobileAmount},
                                ]
                              : null;
                          final method = splitTender ? 'SPLIT' : paymentMethod;
                          Navigator.pop(context);
                          final result = await ApiService.completeAppointment(
                            appointmentId: appt.id,
                            paymentMethod: method,
                            tip: tip,
                            guardSides: guardController.text.trim(),
                            neckline: necklineController.text.trim(),
                            beardNotes: beardController.text.trim().isNotEmpty ? beardController.text.trim() : null,
                            customNotes: appt.notes,
                            loyaltyPointsToRedeem: loyaltyPoints,
                            photoUrl: photoUrlController.text.trim().isNotEmpty ? photoUrlController.text.trim() : null,
                            tenders: tenders,
                          );

                          if (result == null) {
                            if (queueOfflineOnFailure) {
                              await OfflineCacheService.enqueueSync({
                                'type': 'complete_service',
                                'appointmentId': appt.id,
                                'paymentMethod': method,
                                'tip': tip,
                                'discount': loyaltyDiscount,
                                'loyaltyPointsToRedeem': loyaltyPoints,
                                'guardSides': guardController.text.trim(),
                                'neckline': necklineController.text.trim(),
                                'beardNotes': beardController.text.trim().isNotEmpty ? beardController.text.trim() : null,
                                'customNotes': appt.notes,
                                if (tenders != null) 'tenders': tenders,
                              });
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    queueOfflineOnFailure ? 'Offline — checkout queued for sync' : 'Checkout failed',
                                  ),
                                ),
                              );
                            }
                            completed = queueOfflineOnFailure;
                            return;
                          }

                          completed = true;
                          if (result.haircutHistoryId != null &&
                              photoUrlController.text.trim().isNotEmpty) {
                            await ApiService.attachHaircutPhotos(
                              historyId: result.haircutHistoryId!,
                              photoUrls: [photoUrlController.text.trim()],
                            );
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Complete · ${result.totalEtb.toStringAsFixed(0)} ETB'
                                  '${result.barberCommissionEtb > 0 ? ' · you earned ${result.barberCommissionEtb.toStringAsFixed(0)}' : ''}',
                                ),
                              ),
                            );
                          }
                        },
                  child: Text('Complete · ${total.toStringAsFixed(0)} ETB', style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  guardController.dispose();
  necklineController.dispose();
  beardController.dispose();
  photoUrlController.dispose();
  return completed;
}

InputDecoration _fieldDeco(String label) => InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.grey, fontSize: 12),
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
                  label: Text(o, style: TextStyle(fontSize: 11, color: selected == o ? Colors.black : Colors.white)),
                  selected: selected == o,
                  selectedColor: Colors.amber,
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
                  label: Text(o.toStringAsFixed(0), style: TextStyle(fontSize: 11, color: selected == o ? Colors.black : Colors.white)),
                  selected: selected == o,
                  selectedColor: Colors.amber,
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
                  label: Text('$o', style: TextStyle(fontSize: 11, color: selected == o ? Colors.black : Colors.white)),
                  selected: selected == o,
                  selectedColor: Colors.amber,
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
