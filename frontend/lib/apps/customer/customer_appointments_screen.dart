import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/models/booking_prefill.dart';
import '../../core/models/models.dart';
import '../../core/services/api/customer_api.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/customer_guard.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/k_confirm_dialog.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';
import 'booking_flow_screen.dart';
import 'widgets/customer_appointment_row.dart';

/// Every upcoming / in-progress booking. Pops `true` when something changed so the home
/// screen can refresh.
class CustomerAppointmentsScreen extends StatefulWidget {
  final List<AppointmentSummary> initial;
  final void Function(AppointmentSummary appointment)? onPayDeposit;
  final void Function(AppointmentSummary appointment)? onPaymentStatus;
  final void Function(AppointmentSummary appointment)? onSubmitReference;

  const CustomerAppointmentsScreen({
    super.key,
    this.initial = const [],
    this.onPayDeposit,
    this.onPaymentStatus,
    this.onSubmitReference,
  });

  @override
  State<CustomerAppointmentsScreen> createState() => _CustomerAppointmentsScreenState();
}

class _CustomerAppointmentsScreenState extends State<CustomerAppointmentsScreen> {
  late List<AppointmentSummary> _appointments = List.of(widget.initial);
  bool _loading = false;
  bool _changed = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    if (_appointments.isEmpty) setState(() => _loading = true);
    final list = await ApiService.getUpcomingAppointments();
    if (!mounted) return;
    setState(() {
      _appointments = list;
      _loading = false;
    });
  }

  Future<void> _cancel(AppointmentSummary appt) async {
    final locale = Localizations.localeOf(context).toString();
    final when = appt.startTime != null
        ? DateFormat('EEE, MMM d • HH:mm', locale).format(appt.startTime!)
        : 'the scheduled time';
    final confirmed = await showKConfirmDialog(
      context,
      title: 'Cancel booking?',
      message: '${appt.serviceName} with ${appt.barberName ?? 'your barber'} on $when will be released.',
      confirmLabel: 'Cancel booking',
      cancelLabel: 'Keep',
      destructive: true,
      icon: Icons.event_busy_rounded,
    );
    if (!confirmed || !mounted) return;

    final result = await ApiService.cancelBooking(appt.id);
    if (!mounted) return;
    if (result.isSuccess) {
      _changed = true;
      await CustomerApi.cancelWaitlistForAppointment(appt.id);
      if (!mounted) return;
      showKemekemToast(context, title: 'Booking cancelled', message: 'Your slot has been released.');
      _refresh();
    } else {
      showKemekemToast(
        context,
        title: "Couldn't cancel",
        message: result.isNetworkError ? UserMessages.cannotConnect : UserMessages.friendly(result.error),
        isError: true,
      );
    }
  }

  Future<void> _bookAgain(AppointmentSummary appt) async {
    if (!requireCustomerLinked(context, action: 'book an appointment')) return;
    final branchId = context.read<AppBranchState>().selectedBranchId;
    final booked = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => BookingFlowScreen(
          prefill: BookingPrefill(
            branchId: branchId.isEmpty ? null : branchId,
            serviceName: appt.serviceName,
            barberId: appt.barberId,
          ),
        ),
      ),
    );
    if (booked == true) {
      _changed = true;
      _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final booked = _appointments.where((a) => a.status == 'BOOKED' || a.status == 'PENDING_PAYMENT').toList();
    final active = _appointments.where((a) => a.status == 'ARRIVED' || a.status == 'IN_SERVICE').toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(_changed);
      },
      child: Scaffold(
        backgroundColor: KemekemColors.bg,
        appBar: AppBar(title: Text('Your bookings', style: kemekemDisplay(context, size: 20))),
        body: RefreshIndicator(
          color: KemekemColors.goldBright,
          onRefresh: _refresh,
          child: _loading
              ? ListView(
                  padding: const EdgeInsets.all(20),
                  children: const [KSkeletonList(count: 4, trailing: true)],
                )
              : _appointments.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(height: MediaQuery.of(context).size.height * 0.2),
                        KEmptyState(
                          icon: Icons.event_available_rounded,
                          title: 'No upcoming bookings',
                          description: 'Book a cut and it will show up here with live arrival estimates.',
                          actionLabel: 'Book now',
                          onAction: () async {
                            final booked = await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(builder: (_) => const BookingFlowScreen()),
                            );
                            if (booked == true) {
                              _changed = true;
                              _refresh();
                            }
                          },
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                      children: [
                        if (active.isNotEmpty) ...[
                          Text('IN PROGRESS', style: kemekemLabel(color: KemekemColors.goldBright)),
                          const SizedBox(height: 10),
                          KBentoTile(
                            light: true,
                            child: Column(
                              children: active
                                  .asMap()
                                  .entries
                                  .map((entry) => KFadeSlideIn(
                                        index: entry.key,
                                        child: CustomerAppointmentRow(
                                          appointment: entry.value,
                                          onSubmitReference: widget.onSubmitReference == null
                                              ? null
                                              : () => widget.onSubmitReference!(entry.value),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        if (booked.isNotEmpty) ...[
                          Text('UPCOMING', style: kemekemLabel(color: KemekemColors.textMuted)),
                          const SizedBox(height: 10),
                          KBentoTile(
                            light: true,
                            child: Column(
                              children: booked
                                  .asMap()
                                  .entries
                                  .map((entry) => KFadeSlideIn(
                                        index: entry.key,
                                        child: CustomerAppointmentRow(
                                          appointment: entry.value,
                                          onCancel: () => _cancel(entry.value),
                                          onBookAgain: () => _bookAgain(entry.value),
                                          onPayDeposit: widget.onPayDeposit == null
                                              ? null
                                              : () => widget.onPayDeposit!(entry.value),
                                          onPaymentStatus: widget.onPaymentStatus == null
                                              ? null
                                              : () => widget.onPaymentStatus!(entry.value),
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
        ),
      ),
    );
  }
}
