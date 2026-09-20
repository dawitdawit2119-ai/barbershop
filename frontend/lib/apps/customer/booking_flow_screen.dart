import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/models/booking_prefill.dart';
import '../../core/models/models.dart';
import '../../core/services/api_service.dart';
import '../../core/services/app_branch_state.dart';
import '../../core/services/auth_state.dart';
import '../../core/services/customer_guard.dart';
import '../../core/services/customer_profile_state.dart';
import '../../core/services/session_helpers.dart';
import '../../core/theme/kemekem_theme.dart';
import '../../core/utils/money.dart';
import '../../core/utils/user_messages.dart';
import '../../core/widgets/k_layouts.dart';
import '../../core/widgets/k_premium.dart';
import '../../core/widgets/k_widgets.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/motion.dart';
import '../../core/widgets/skeletons.dart';
import 'deposit_checkout_dialog.dart';

class BookingFlowScreen extends StatefulWidget {
  final BookingPrefill? prefill;

  const BookingFlowScreen({super.key, this.prefill});

  @override
  State<BookingFlowScreen> createState() => _BookingFlowScreenState();
}

class _BookingFlowScreenState extends State<BookingFlowScreen> {
  int _step = 0;
  bool _loading = true;
  String? _error;

  List<BranchOption> _branches = [];
  BranchCatalog? _catalog;
  BranchOption? _selectedBranch;
  ServiceOption? _selectedService;
  BarberOption? _selectedBarber;
  bool _anyBarber = false;
  DateTime _selectedDate = DateTime.now();
  DateTime? _selectedSlot;
  FastestSlotOption? _fastestSlot;
  List<DateTime> _slots = [];
  PriceQuote? _priceQuote;
  List<StyleRecommendation> _styleRecommendations = [];
  String? _selectedStyle;
  String? _mapSelectedBranchId;
  @override
  void initState() {
    super.initState();
    _selectedStyle = widget.prefill?.styleNotes;
    _loadBranches();
    _loadStyleRecommendations();
  }

  Future<void> _loadStyleRecommendations() async {
    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final customerId = profileState.customerId(session);
    final styles = await ApiService.getStyleRecommendations(
      customerId: customerId.isEmpty ? null : customerId,
    );
    if (mounted) setState(() => _styleRecommendations = styles);
  }

  Future<void> _loadBranches() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final branches = await ApiService.getBookingBranches();
    if (!mounted) return;

    final preferredId = widget.prefill?.branchId ?? context.read<AppBranchState>().selectedBranchId;
    BranchOption? preselected;
    if (branches.isNotEmpty) {
      preselected = branches.cast<BranchOption?>().firstWhere(
            (b) => b?.id == preferredId,
            orElse: () => branches.first,
          );
    }

    setState(() {
      _branches = branches;
      _loading = false;
      if (branches.isEmpty) {
        _error = 'No branches available';
      } else if (preselected != null) {
        _selectBranch(preselected, skipSetState: true);
        _mapSelectedBranchId = preselected.id;
        _step = 1;
        _loadCatalog(preselected);
      }
    });
  }

  Future<void> _loadCatalog(BranchOption branch) async {
    setState(() => _loading = true);
    final catalog = await ApiService.getBookingCatalog(branch.id);
    if (!mounted) return;
    setState(() {
      _catalog = catalog;
      _loading = false;
      if (catalog == null || catalog.services.isEmpty) {
        _error = 'No services at this branch yet';
      } else {
        _error = null;
        _applyPrefill(catalog);
      }
    });
  }

  void _applyPrefill(BranchCatalog catalog) {
    final prefill = widget.prefill;
    if (prefill == null) return;

    if (prefill.serviceId != null) {
      for (final s in catalog.services) {
        if (s.id == prefill.serviceId) {
          _selectedService = s;
          break;
        }
      }
    } else if (prefill.serviceName != null) {
      for (final s in catalog.services) {
        if (s.name == prefill.serviceName) {
          _selectedService = s;
          break;
        }
      }
    }

    if (prefill.barberId != null) {
      for (final b in catalog.barbers) {
        if (b.id == prefill.barberId) {
          _selectedBarber = b;
          break;
        }
      }
      _anyBarber = _selectedBarber == null;
    }
  }

  Future<void> _selectBranch(BranchOption branch, {bool skipSetState = false}) async {
    if (!skipSetState) {
      setState(() {
        _loading = true;
        _selectedBranch = branch;
        _selectedService = null;
        _selectedBarber = null;
        _anyBarber = false;
        _selectedSlot = null;
        _fastestSlot = null;
        _slots = [];
        _priceQuote = null;
      });
    } else {
      _selectedBranch = branch;
    }

    if (!skipSetState) {
      await _loadCatalog(branch);
      if (!mounted) return;
      setState(() => _step = 1);
    }
  }

  Future<void> _fetchPricingQuote() async {
    if (_selectedService == null || _selectedSlot == null) return;
    final quote = await ApiService.getPricingQuote(
      serviceId: _selectedService!.id,
      barberId: _selectedBarber?.id,
      bookingTime: _selectedSlot!,
    );
    if (mounted) setState(() => _priceQuote = quote);
  }

  int _slotRequestId = 0;

  Future<void> _loadSlots() async {
    if (_selectedBranch == null || _selectedService == null) return;

    final requestId = ++_slotRequestId;
    setState(() {
      _loading = true;
      _priceQuote = null;
    });

    if (_anyBarber) {
      final fastest = await ApiService.getFastestSlot(
        _selectedBranch!.id,
        _selectedService!.id,
        _selectedDate,
      );
      if (!mounted || requestId != _slotRequestId) return;
      setState(() {
        _fastestSlot = fastest;
        // Never pre-select: the customer taps the fastest-slot card to choose it.
        _selectedSlot = null;
        _selectedBarber = fastest != null
            ? BarberOption(
                id: fastest.barberId,
                fullName: fastest.barberName,
                rating: fastest.barberRating,
                totalReviews: 0,
                available: true,
              )
            : null;
        _loading = false;
      });
      return;
    }

    if (_selectedBarber == null) {
      setState(() => _loading = false);
      return;
    }

    final slots = await ApiService.getAvailableSlots(
      _selectedBarber!.id,
      _selectedService!.id,
      _selectedDate,
    );

    if (!mounted || requestId != _slotRequestId) return;
    setState(() {
      _slots = slots;
      // Leave the choice to the customer; the grid tags the earliest slot instead.
      _selectedSlot = null;
      _loading = false;
    });
  }

  Future<void> _selectSlot(DateTime slot) async {
    setState(() => _selectedSlot = slot);
    await _fetchPricingQuote();
  }

  Future<void> _joinWaitlist() async {
    if (_selectedBranch == null || _selectedService == null) return;
    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final entry = await ApiService.joinSlotWaitlist(
      branchId: _selectedBranch!.id,
      customerName: customerDisplayName(session, profileState),
      customerPhone: customerPhone(session, profileState),
      customerId: customerId(session, profileState),
      serviceId: _selectedService!.id,
      preferredBarberId: _selectedBarber?.id,
    );
    if (!mounted) return;
    if (entry == null) {
      showKemekemToast(
        context,
        title: "Couldn't join the waitlist",
        message: UserMessages.genericFailure,
        isError: true,
      );
      return;
    }
    showKemekemToast(
      context,
      title: "You're on the waitlist",
      message: "We'll notify you if a slot opens up.",
      icon: Icons.hourglass_top_rounded,
    );
    Navigator.of(context).pop(false);
  }

  Future<void> _confirmBooking() async {
    if (_selectedBranch == null || _selectedService == null || _selectedBarber == null || _selectedSlot == null) {
      return;
    }

    if (!requireCustomerLinked(context, action: 'book an appointment')) return;

    setState(() => _loading = true);

    final session = context.read<AuthState>().session;
    final profileState = context.read<CustomerProfileState>();
    final styleNote = _selectedStyle != null ? 'Style: $_selectedStyle' : null;
    final bookingResult = await ApiService.createBooking(
      branchId: _selectedBranch!.id,
      barberId: _selectedBarber!.id,
      serviceId: _selectedService!.id,
      startTime: _selectedSlot!,
      customerId: customerId(session, profileState),
      notes: styleNote,
    );

    if (!mounted) return;

    if (!bookingResult.isSuccess || bookingResult.data == null) {
      setState(() => _loading = false);
      showKemekemToast(
        context,
        title: 'Booking unavailable',
        message: bookingResult.isNetworkError
            ? UserMessages.cannotConnect
            : UserMessages.friendly(
                bookingResult.error,
                fallback: 'That time slot is no longer available. Please pick another one.',
              ),
        isError: true,
      );
      return;
    }

    var confirmation = bookingResult.data!;
    setState(() => _loading = false);

    var depositCancelled = false;
    if (confirmation.needsDepositPayment) {
      final deposit = await runDepositCheckout(
        context,
        appointmentId: confirmation.appointmentId,
        customerEmail: session?.email ?? '',
      );
      if (!mounted) return;
      if (deposit?.status != null) confirmation = deposit!.status!;
      depositCancelled = deposit?.isCancelled ?? false;
    }

    if (!mounted) return;

    final result = confirmation;
    final locale = Localizations.localeOf(context).toString();
    await showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: KemekemColors.cardLight,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.xl)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: KemekemColors.goldBright.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.check_rounded, color: Colors.black, size: 28),
              ),
              const SizedBox(height: 16),
              Text(
                result.needsDepositPayment ? 'Booking reserved' : 'Booking confirmed',
                style: kemekemDisplay(context, size: 24, color: Colors.black),
              ),
              const SizedBox(height: 8),
              Text(
                '${result.serviceName} with ${result.barberName}',
                style: const TextStyle(color: Colors.black54, fontSize: 15),
              ),
              const SizedBox(height: 16),
              _summaryRow('When', DateFormat('EEE, MMM d • HH:mm', locale).format(result.startTime)),
              _summaryRow('Branch', result.branchName),
              _summaryRow('Total', formatEtb(result.priceEtb), bold: true),
              if (result.depositEtb > 0)
                _summaryRow(
                  result.depositPaid ? 'Deposit paid' : 'Deposit due',
                  formatEtb(result.depositEtb),
                  bold: result.depositPaid,
                ),
              if (result.needsDepositPayment && !result.depositPaid)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    depositCancelled
                        ? 'Your slot is reserved for a short while. Pay the deposit from your bookings to confirm it.'
                        : 'Complete your deposit to secure this slot. You can also pay from your bookings.',
                    style: const TextStyle(color: Colors.black54, fontSize: 13, height: 1.35),
                  ),
                ),
              if (_selectedStyle != null) _summaryRow('Style', _selectedStyle!),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(KemekemRadii.pill)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pop(context, true);
                  },
                  child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _goBack() {
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      setState(() => _step -= 1);
    }
  }

  /// Hardware / gesture back walks through the steps instead of leaving the flow.
  void _onPopInvoked(bool didPop, Object? result) {
    if (didPop || _step == 0) return;
    setState(() => _step -= 1);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (_step == 0 && !_loading && _error == null) {
      return PopScope(
        canPop: true,
        child: Scaffold(
          backgroundColor: KemekemColors.bg,
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              tooltip: 'Back',
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), shape: BoxShape.circle),
                child: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
              ),
              onPressed: _goBack,
            ),
          ),
          body: _buildStep(l10n),
        ),
      );
    }

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: _onPopInvoked,
      child: Scaffold(
        backgroundColor: KemekemColors.bg,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
          title: _step == 4
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_stepTitle(),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: kemekemDisplay(context, size: 18)),
                    Text('Step ${_step + 1} of 5', style: kemekemLabel(color: KemekemColors.textMuted)),
                  ],
                ),
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: _goBack,
          ),
        ),
        body: Column(
          children: [
            if (_step != 4)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: _step == 1
                    ? Row(
                        children: List.generate(5, (i) {
                          final active = i <= _step;
                          return Expanded(
                            child: Container(
                              height: 6,
                              margin: EdgeInsets.only(right: i < 4 ? 4 : 0),
                              decoration: BoxDecoration(
                                color: active ? KemekemColors.goldBright : KemekemColors.border,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          );
                        }),
                      )
                    : Row(
                        children: List.generate(5, (i) {
                          final active = i <= _step;
                          final current = i == _step;
                          return Padding(
                            padding: EdgeInsets.only(right: i < 4 ? 8 : 0),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: current ? 28 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: active ? KemekemColors.goldBright : KemekemColors.border,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          );
                        }),
                      ),
              ),
            Expanded(
              child: _loading
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: KSkeletonScreen(showStats: false, rows: 5),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: KErrorBanner(
                              message: _error!,
                              onRetry: _selectedBranch == null
                                  ? _loadBranches
                                  : () => _loadCatalog(_selectedBranch!),
                            ),
                          ),
                        )
                      : _buildStep(l10n),
            ),
          ],
        ),
      ),
    );
  }

  String _stepTitle() {
    switch (_step) {
      case 0:
        return 'Choose Branch';
      case 1:
        return 'Choose Service';
      case 2:
        return 'Choose Barber';
      case 3:
        return 'Pick Date & Time';
      case 4:
        return 'Confirm Booking';
      default:
        return 'Book Appointment';
    }
  }

  Widget _buildStep(AppLocalizations l10n) {
    switch (_step) {
      case 0:
        final mapItems = _branches
            .map((b) => MapLocationItem(
                  id: b.id,
                  name: b.name,
                  subtitle: b.area,
                  distance: '${b.chairsCount} chairs',
                ))
            .toList();
        return KImmersiveMapShell(
          map: mapItems.isEmpty
              ? const Center(child: Text('No locations available'))
              : KMapLocationPicker(
                  fullBleed: true,
                  title: 'Nearby',
                  items: mapItems,
                  selectedId: _mapSelectedBranchId ?? _selectedBranch?.id,
                  onSelect: (item) {
                    final branch = _branches.firstWhere((b) => b.id == item.id);
                    setState(() => _mapSelectedBranchId = item.id);
                    _selectBranch(branch);
                  },
                ),
          bottomList: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [
              Text('All locations', style: kemekemDisplay(context, size: 20)),
              const SizedBox(height: 12),
              ..._branches.asMap().entries.map((entry) {
                final index = entry.key;
                final branch = entry.value;
                return KFadeSlideIn(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: KBentoTile(
                      onTap: () {
                        setState(() => _mapSelectedBranchId = branch.id);
                        _selectBranch(branch);
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: KemekemGradients.shop(index),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.storefront_rounded, color: KemekemColors.gold, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(branch.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                                Text('${branch.area} · ${branch.chairsCount} chairs',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: KemekemColors.textMuted, fontSize: 12)),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded, color: KemekemColors.textMuted),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      case 1:
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            KBentoTile(
              gradient: KemekemGradients.shop(0),
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Icon(Icons.storefront_rounded, color: KemekemColors.goldBright, size: 28),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Menu at', style: kemekemLabel(color: KemekemColors.textSecondary)),
                        Text(_selectedBranch?.name ?? '', style: kemekemDisplay(context, size: 22)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_styleRecommendations.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('AI style match', style: kemekemLabel(color: KemekemColors.goldBright)),
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _styleRecommendations.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final style = _styleRecommendations[i];
                    final selected = _selectedStyle == style.styleName;
                    return KChip(
                      label: '${style.styleName} ${style.matchPercentage}%',
                      selected: selected,
                      onTap: () => setState(() => _selectedStyle = selected ? null : style.styleName),
                    );
                  },
                ),
              ),
            ],
            const SizedBox(height: 20),
            ...(_catalog?.services.toList().asMap().entries.map(
                      (entry) => KFadeSlideIn(
                        index: entry.key,
                        child: KServiceMenuRow(
                          index: entry.key,
                          name: entry.value.name,
                          description: entry.value.description,
                          minutes: entry.value.durationMinutes,
                          priceEtb: entry.value.priceEtb,
                          onTap: () => setState(() {
                            _selectedService = entry.value;
                            _step = 2;
                          }),
                        ),
                      ),
                    ) ??
                []),
          ],
        );
      case 2:
        final barbers = _catalog?.barbers.where((b) => b.available).toList() ?? [];
        return CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pick your barber', style: kemekemDisplay(context, size: 26)),
                    const SizedBox(height: 6),
                    Text('Grid view — tap to select', style: TextStyle(color: KemekemColors.textSecondary)),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.82,
                ),
                delegate: SliverChildListDelegate([
                  KFadeSlideIn(
                    index: 0,
                    child: KBarberGridCard(
                      name: 'Any available',
                      caption: 'Fastest available',
                      fastest: true,
                      selected: _anyBarber,
                      onTap: () => setState(() {
                        _anyBarber = true;
                        _selectedBarber = null;
                        _step = 3;
                        _loadSlots();
                      }),
                    ),
                  ),
                  ...barbers.asMap().entries.map(
                        (entry) => KFadeSlideIn(
                          index: entry.key + 1,
                          child: KBarberGridCard(
                            name: entry.value.fullName,
                            rating: entry.value.rating,
                            reviews: entry.value.totalReviews,
                            selected: !_anyBarber && _selectedBarber?.id == entry.value.id,
                            onTap: () => setState(() {
                              _anyBarber = false;
                              _selectedBarber = entry.value;
                              _step = 3;
                              _loadSlots();
                            }),
                          ),
                        ),
                      ),
                ]),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        );
      case 3:
        final price = _priceQuote?.finalPriceEtb ?? _selectedService?.priceEtb ?? 0;
        final barberName = _selectedBarber?.fullName ?? 'Any available';
        final locale = Localizations.localeOf(context).toString();
        final noSlots = (_anyBarber && _fastestSlot == null) || (!_anyBarber && _slots.isEmpty);
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    KVerticalWeekStrip(
                      selected: _selectedDate,
                      days: 10,
                      onSelect: (date) {
                        setState(() => _selectedDate = date);
                        _loadSlots();
                      },
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_selectedBarber != null && !_anyBarber) ...[
                              KBentoTile(
                                gradient: KemekemGradients.avatar(_selectedBarber!.fullName),
                                padding: const EdgeInsets.all(16),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 28,
                                      backgroundColor: Colors.black26,
                                      child: Text(_selectedBarber!.fullName[0],
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                  child: Text(_selectedBarber!.fullName,
                                                      style:
                                                          const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                                              const SizedBox(width: 6),
                                              const KBadge(label: 'PRO', compact: true),
                                            ],
                                          ),
                                          Text('★ ${_selectedBarber!.rating.toStringAsFixed(1)}',
                                              style: TextStyle(color: KemekemColors.goldBright, fontSize: 12)),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],
                            Text(DateFormat('EEEE, MMM d', locale).format(_selectedDate),
                                style: kemekemDisplay(context, size: 18)),
                            const SizedBox(height: 4),
                            Text(_anyBarber ? 'Tap the slot to choose it' : 'Select a time slot',
                                style: kemekemLabel(color: KemekemColors.textSecondary)),
                            const SizedBox(height: 16),
                            if (_anyBarber && _fastestSlot != null)
                              KFadeSlideIn(
                                child: _FastestSlotCard(
                                  slot: _fastestSlot!,
                                  selected: _selectedSlot != null &&
                                      _selectedSlot!.isAtSameMomentAs(_fastestSlot!.startTime),
                                  locale: locale,
                                  onTap: () => _selectSlot(_fastestSlot!.startTime),
                                ),
                              )
                            else if (noSlots) ...[
                              Text('No slots on this day — try another day or join the waitlist.',
                                  style: TextStyle(color: KemekemColors.textSecondary)),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _joinWaitlist,
                                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                                icon: const Icon(Icons.hourglass_empty_rounded),
                                label: Text(l10n.joinWaitlist),
                              ),
                            ] else
                              KFadeSlideIn(
                                child: KTimeSlotGrid(
                                  slots: _slots,
                                  selected: _selectedSlot,
                                  onSelect: _selectSlot,
                                ),
                              ),
                            if (_priceQuote != null && _selectedSlot != null) ...[
                              const SizedBox(height: 16),
                              Text(_priceQuote!.reasonLabel, style: kemekemLabel(color: KemekemColors.goldBright)),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!noSlots)
              KStickyBookingFooter(
                summary: '${_selectedService?.name ?? 'Service'} · $barberName',
                price: formatEtb(price),
                buttonLabel: 'Continue',
                enabled: _selectedSlot != null,
                disabledHint: 'Pick a time to continue',
                onConfirm: () => setState(() => _step = 4),
              ),
          ],
        );
      case 4:
        final price = _priceQuote?.finalPriceEtb ?? _selectedService!.priceEtb;
        final locale = Localizations.localeOf(context).toString();
        final rows = <(String, String)>[
          ('Branch', _selectedBranch?.name ?? ''),
          ('Service', _selectedService?.name ?? ''),
          ('Barber', _selectedBarber?.fullName ?? 'Any available'),
          (
            'When',
            '${DateFormat('EEE, MMM d', locale).format(_selectedSlot!)} · ${DateFormat('HH:mm', locale).format(_selectedSlot!)}'
          ),
        ];
        if (_selectedStyle != null) rows.add(('Style', _selectedStyle!));
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  KBoardingPass(
                    title: _selectedService?.name ?? 'Appointment',
                    subtitle: _selectedBranch?.name ?? '',
                    rows: rows,
                    total: formatEtb(price),
                    header: Row(
                      children: [
                        Icon(Icons.content_cut_rounded, color: KemekemColors.gold.withValues(alpha: 0.8), size: 32),
                        const SizedBox(width: 12),
                        Text('Your appointment ticket', style: kemekemLabel(color: KemekemColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            KStickyBookingFooter(
              summary: _selectedService?.name ?? 'Booking',
              price: formatEtb(price),
              buttonLabel: l10n.confirmBooking,
              loading: _loading,
              onConfirm: _confirmBooking,
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  color: bold ? Colors.black : Colors.black54, fontWeight: bold ? FontWeight.w700 : FontWeight.normal)),
          Flexible(
              child: Text(value,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                      color: Colors.black,
                      fontSize: bold ? 18 : 14))),
        ],
      ),
    );
  }
}

/// The single "fastest available" slot for the Any-barber path. Tapping it is the selection.
class _FastestSlotCard extends StatelessWidget {
  final FastestSlotOption slot;
  final bool selected;
  final String locale;
  final VoidCallback onTap;

  const _FastestSlotCard({required this.slot, required this.selected, required this.locale, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final time = DateFormat('HH:mm', locale).format(slot.startTime);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Fastest slot $time with ${slot.barberName}',
      child: Material(
        color: selected ? KemekemColors.cardLight : KemekemColors.surfaceElevated,
        borderRadius: BorderRadius.circular(KemekemRadii.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(KemekemRadii.lg),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(KemekemRadii.lg),
              border: Border.all(
                  color: selected ? KemekemColors.cardLight : KemekemColors.goldBright.withValues(alpha: 0.6),
                  width: selected ? 1 : 1.5),
            ),
            child: Row(
              children: [
                Icon(Icons.bolt_rounded, color: selected ? Colors.black : KemekemColors.goldBright, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Earliest · $time',
                        style: TextStyle(
                            color: selected ? Colors.black : KemekemColors.textPrimary, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        slot.barberName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: selected ? Colors.black54 : KemekemColors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_circle_rounded : Icons.radio_button_off_rounded,
                  color: selected ? Colors.black : KemekemColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
