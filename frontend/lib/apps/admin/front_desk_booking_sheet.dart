import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import 'widgets/admin_states.dart';

/// Ethiopian mobile numbers: +2519XXXXXXXX / +2517XXXXXXXX, 09XXXXXXXX, 07XXXXXXXX.
final RegExp _ethiopianPhone = RegExp(r'^(\+251|0)?[79]\d{8}$');

String? validateEthiopianPhone(String? raw) {
  final v = (raw ?? '').replaceAll(RegExp(r'[\s-]'), '');
  if (v.isEmpty) return 'Phone number is required';
  if (!_ethiopianPhone.hasMatch(v)) return 'Enter an Ethiopian mobile number, e.g. +251911234567';
  return null;
}

String normalizeEthiopianPhone(String raw) {
  var v = raw.replaceAll(RegExp(r'[\s-]'), '');
  if (v.startsWith('0')) v = '+251${v.substring(1)}';
  if (!v.startsWith('+')) v = '+251$v';
  return v;
}

/// Opens the full-height "book for customer" sheet. Resolves to true when a
/// booking was created.
Future<bool> showFrontDeskBookingSheet(
  BuildContext context, {
  required String branchId,
  required BranchCatalog catalog,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: KemekemColors.surfaceElevated,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.95,
      child: _BookingSheet(branchId: branchId, catalog: catalog),
    ),
  );
  return result == true;
}

class _BookingSheet extends StatefulWidget {
  final String branchId;
  final BranchCatalog catalog;

  const _BookingSheet({required this.branchId, required this.catalog});

  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet> {
  static const _dayWindow = 15; // today + 14 days

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController(text: '+251');

  late String _serviceId;
  late String _barberId;
  late DateTime _date;
  List<DateTime> _slots = const [];
  DateTime? _selectedSlot;
  bool _loadingSlots = false;
  bool _submitting = false;
  String? _slotError;
  String? _submitError;
  int _slotRequest = 0;

  @override
  void initState() {
    super.initState();
    _serviceId = widget.catalog.services.first.id;
    _barberId = widget.catalog.barbers.first.id;
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    _loadSlots();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSlots() async {
    final requestId = ++_slotRequest;
    setState(() {
      _loadingSlots = true;
      _slotError = null;
      _selectedSlot = null;
      _slots = const [];
    });
    List<DateTime> slots;
    try {
      slots = await ApiService.getAvailableSlots(_barberId, _serviceId, _date);
    } catch (_) {
      slots = const [];
    }
    if (!mounted || requestId != _slotRequest) return;
    final now = DateTime.now();
    slots = slots.where((s) => s.isAfter(now)).toList();
    setState(() {
      _slots = slots;
      _loadingSlots = false;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final formOk = _formKey.currentState?.validate() ?? false;
    final slotOk = _selectedSlot != null;
    setState(() {
      _slotError = slotOk ? null : 'Pick a time slot';
      _submitError = null;
    });
    if (!formOk || !slotOk) return;

    setState(() => _submitting = true);
    final phone = normalizeEthiopianPhone(_phoneCtrl.text.trim());
    final name = _nameCtrl.text.trim();

    final customer = await ApiService.lookupOrCreateCustomer(phone: phone, fullName: name);
    if (!mounted) return;
    if (customer == null || customer['id'] == null) {
      setState(() {
        _submitting = false;
        _submitError = "Couldn't find or create this customer. Check the phone number and try again.";
      });
      return;
    }

    final result = await ApiService.createBooking(
      branchId: widget.branchId,
      barberId: _barberId,
      serviceId: _serviceId,
      startTime: _selectedSlot!,
      customerId: customer['id'].toString(),
      notes: 'Booked by front desk',
    );
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _submitting = false;
      _submitError = result.isNetworkError
          ? UserMessages.cannotConnect
          : UserMessages.friendly(result.error, fallback: "Booking couldn't be created. Please try again.");
    });
    // The slot may have been taken meanwhile; refresh so the desk sees the truth.
    if (result.isServerRejection) _loadSlots();
  }

  ServiceOption get _service => widget.catalog.services.firstWhere((s) => s.id == _serviceId);

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final days = List.generate(_dayWindow, (i) => DateTime(today.year, today.month, today.day + i));

    return PopScope(
      canPop: !_submitting,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Book for customer',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: KemekemColors.goldBright, fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
                  icon: const Icon(Icons.close, color: Colors.white54),
                ),
              ],
            ),
          ),
          Expanded(
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Enter the customer name' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(labelText: 'Phone', hintText: '+2519XXXXXXXX'),
                    validator: validateEthiopianPhone,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _serviceId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Service'),
                    items: widget.catalog.services
                        .map((s) => DropdownMenuItem(
                              value: s.id,
                              child: Text('${s.name} · ${formatEtb(s.priceEtb)}', maxLines: 1, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: _submitting
                        ? null
                        : (v) {
                            if (v == null || v == _serviceId) return;
                            setState(() => _serviceId = v);
                            _loadSlots();
                          },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _barberId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Barber'),
                    items: widget.catalog.barbers
                        .map((b) => DropdownMenuItem(
                              value: b.id,
                              child: Text(b.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: _submitting
                        ? null
                        : (v) {
                            if (v == null || v == _barberId) return;
                            setState(() => _barberId = v);
                            _loadSlots();
                          },
                  ),
                  const SizedBox(height: 16),
                  const Text('Date', style: TextStyle(color: Colors.white54, fontSize: 13)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: days.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) {
                        final d = days[i];
                        final selected = d == _date;
                        return ChoiceChip(
                          selected: selected,
                          selectedColor: KemekemColors.goldBright,
                          showCheckmark: false,
                          label: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                i == 0 ? 'Today' : DateFormat('EEE').format(d),
                                style: TextStyle(fontSize: 11, color: selected ? Colors.black : Colors.white70),
                              ),
                              Text(
                                DateFormat('d MMM').format(d),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.black : Colors.white,
                                ),
                              ),
                            ],
                          ),
                          onSelected: _submitting
                              ? null
                              : (_) {
                                  if (d == _date) return;
                                  setState(() => _date = d);
                                  _loadSlots();
                                },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Available slots', style: TextStyle(color: Colors.white54, fontSize: 13)),
                      ),
                      Text(
                        '${_service.durationMinutes} min',
                        style: const TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loadingSlots)
                    Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator(color: KemekemColors.goldBright)),
                    )
                  else if (_slots.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(10)),
                      child: Row(
                        children: [
                          const Icon(Icons.event_busy_outlined, color: Colors.white38, size: 18),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'No free slots for this barber on this day. Try another date or barber.',
                              style: TextStyle(color: Colors.white60, fontSize: 13),
                            ),
                          ),
                          TextButton(onPressed: _loadSlots, child: const Text('Reload')),
                        ],
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _slots.map((s) {
                        final selected = _selectedSlot == s;
                        return ChoiceChip(
                          label: Text(
                            DateFormat('HH:mm').format(s.toLocal()),
                            style: TextStyle(color: selected ? Colors.black : Colors.white, fontSize: 13),
                          ),
                          selected: selected,
                          selectedColor: KemekemColors.goldBright,
                          showCheckmark: false,
                          onSelected: _submitting
                              ? null
                              : (_) => setState(() {
                                    _selectedSlot = s;
                                    _slotError = null;
                                  }),
                        );
                      }).toList(),
                    ),
                  AdminInlineError(_slotError),
                  AdminInlineError(_submitError),
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.of(context).viewInsets.bottom + 16),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: KemekemColors.goldBright,
                foregroundColor: Colors.black,
                disabledBackgroundColor: KemekemColors.goldBright.withValues(alpha: 0.4),
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: _submitting || _loadingSlots ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black),
                    )
                  : Text(
                      _selectedSlot == null
                          ? 'Book'
                          : 'Book · ${DateFormat('EEE d MMM, HH:mm').format(_selectedSlot!.toLocal())}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
