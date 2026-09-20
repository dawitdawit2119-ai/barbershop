import 'json_utils.dart';
export 'json_utils.dart' show numToDouble;
export 'finance_models.dart';
export 'operations_models.dart';

class AdminServiceDto {
  final String id;
  final String branchId;
  final String name;
  final String description;
  final int durationMinutes;
  final double priceEtb;

  AdminServiceDto({
    required this.id,
    required this.branchId,
    required this.name,
    required this.description,
    required this.durationMinutes,
    required this.priceEtb,
  });

  factory AdminServiceDto.fromJson(Map<String, dynamic> json) {
    return AdminServiceDto(
      id: json['id'] ?? '',
      branchId: json['branchId'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      durationMinutes: json['durationMinutes'] ?? 25,
      priceEtb: numToDouble(json['priceEtb']),
    );
  }
}

class AdminBarberDto {
  final String id;
  final String branchId;
  final String fullName;
  final String phone;
  final double rating;
  final String compensationType;
  final double commissionRate;
  final double monthlySalary;
  final double chairRentWeekly;
  final bool available;

  AdminBarberDto({
    required this.id,
    required this.branchId,
    required this.fullName,
    required this.phone,
    required this.rating,
    required this.compensationType,
    required this.commissionRate,
    this.monthlySalary = 0,
    this.chairRentWeekly = 0,
    required this.available,
  });

  factory AdminBarberDto.fromJson(Map<String, dynamic> json) {
    return AdminBarberDto(
      id: json['id'] ?? '',
      branchId: json['branchId'] ?? '',
      fullName: json['fullName'] ?? '',
      phone: json['phone'] ?? '',
      rating: numToDouble(json['rating']),
      compensationType: json['compensationType'] ?? 'COMMISSION',
      commissionRate: numToDouble(json['commissionRate']),
      monthlySalary: numToDouble(json['monthlySalary']),
      chairRentWeekly: numToDouble(json['chairRentWeekly']),
      available: json['available'] ?? true,
    );
  }
}

class ScheduleDto {
  final String id;
  final int dayOfWeek;
  final String dayLabel;
  final String startTime;
  final String endTime;
  final bool active;

  ScheduleDto({
    required this.id,
    required this.dayOfWeek,
    required this.dayLabel,
    required this.startTime,
    required this.endTime,
    required this.active,
  });

  factory ScheduleDto.fromJson(Map<String, dynamic> json) {
    final day = json['dayOfWeek'] ?? 1;
    final label = (json['dayLabel'] as String?)?.trim() ?? '';
    return ScheduleDto(
      id: json['id'] ?? '',
      dayOfWeek: day,
      dayLabel: label.isNotEmpty ? label : weekdayName(day),
      startTime: _formatTime(json['startTime']),
      endTime: _formatTime(json['endTime']),
      active: json['active'] ?? true,
    );
  }

  static String weekdayName(int dayOfWeek) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (dayOfWeek < 1 || dayOfWeek > 7) return 'Day $dayOfWeek';
    return names[dayOfWeek - 1];
  }

  static String _formatTime(dynamic value) {
    if (value == null) return '08:00';
    final s = value.toString();
    return s.length >= 5 ? s.substring(0, 5) : s;
  }
}

class BranchOption {
  final String id;
  final String name;
  final String area;
  final String locationCity;
  final int chairsCount;
  final bool active;
  final double? latitude;
  final double? longitude;

  BranchOption({
    required this.id,
    required this.name,
    required this.area,
    required this.locationCity,
    required this.chairsCount,
    this.active = true,
    this.latitude,
    this.longitude,
  });

  factory BranchOption.fromJson(Map<String, dynamic> json) {
    return BranchOption(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      area: json['area'] ?? '',
      locationCity: json['locationCity'] ?? '',
      chairsCount: json['chairsCount'] ?? 0,
      active: json['active'] ?? true,
      latitude: json['latitude'] != null ? numToDouble(json['latitude']) : null,
      longitude: json['longitude'] != null ? numToDouble(json['longitude']) : null,
    );
  }
}

class ServiceOption {
  final String id;
  final String name;
  final String description;
  final int durationMinutes;
  final double priceEtb;

  ServiceOption({
    required this.id,
    required this.name,
    required this.description,
    required this.durationMinutes,
    required this.priceEtb,
  });

  factory ServiceOption.fromJson(Map<String, dynamic> json) {
    return ServiceOption(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      durationMinutes: json['durationMinutes'] ?? 25,
      priceEtb: numToDouble(json['priceEtb']),
    );
  }
}

class BarberOption {
  final String id;
  final String fullName;
  final double rating;
  final int totalReviews;
  final bool available;

  BarberOption({
    required this.id,
    required this.fullName,
    required this.rating,
    required this.totalReviews,
    required this.available,
  });

  factory BarberOption.fromJson(Map<String, dynamic> json) {
    return BarberOption(
      id: json['id'] ?? '',
      fullName: json['fullName'] ?? '',
      rating: numToDouble(json['rating']),
      totalReviews: json['totalReviews'] ?? 0,
      available: json['available'] ?? true,
    );
  }
}

class BranchCatalog {
  final String branchId;
  final String branchName;
  final String area;
  final List<ServiceOption> services;
  final List<BarberOption> barbers;

  BranchCatalog({
    required this.branchId,
    required this.branchName,
    required this.area,
    required this.services,
    required this.barbers,
  });

  factory BranchCatalog.fromJson(Map<String, dynamic> json) {
    return BranchCatalog(
      branchId: json['branchId'] ?? '',
      branchName: json['branchName'] ?? '',
      area: json['area'] ?? '',
      services: (json['services'] as List<dynamic>? ?? [])
          .map((s) => ServiceOption.fromJson(s as Map<String, dynamic>))
          .toList(),
      barbers: (json['barbers'] as List<dynamic>? ?? [])
          .map((b) => BarberOption.fromJson(b as Map<String, dynamic>))
          .toList(),
    );
  }
}

class FastestSlotOption {
  final String barberId;
  final String barberName;
  final double barberRating;
  final DateTime startTime;
  final int durationMinutes;
  final double priceEtb;

  FastestSlotOption({
    required this.barberId,
    required this.barberName,
    required this.barberRating,
    required this.startTime,
    required this.durationMinutes,
    required this.priceEtb,
  });

  factory FastestSlotOption.fromJson(Map<String, dynamic> json) {
    return FastestSlotOption(
      barberId: json['barberId'] ?? '',
      barberName: json['barberName'] ?? '',
      barberRating: numToDouble(json['barberRating']),
      startTime: DateTime.parse(json['startTime'] as String).toLocal(),
      durationMinutes: json['durationMinutes'] ?? 25,
      priceEtb: numToDouble(json['priceEtb']),
    );
  }
}

class BookingConfirmation {
  final String appointmentId;
  final String branchName;
  final String barberName;
  final String serviceName;
  final DateTime startTime;
  final String status;
  final double priceEtb;
  final double depositEtb;
  final bool depositPaid;
  final bool requiresPayment;

  BookingConfirmation({
    required this.appointmentId,
    required this.branchName,
    required this.barberName,
    required this.serviceName,
    required this.startTime,
    required this.status,
    required this.priceEtb,
    this.depositEtb = 0,
    this.depositPaid = false,
    this.requiresPayment = false,
  });

  bool get needsDepositPayment =>
      requiresPayment || (status == 'PENDING_PAYMENT' && depositEtb > 0 && !depositPaid);

  factory BookingConfirmation.fromJson(Map<String, dynamic> json) {
    return BookingConfirmation(
      appointmentId: json['appointmentId'] ?? '',
      branchName: json['branchName'] ?? '',
      barberName: json['barberName'] ?? '',
      serviceName: json['serviceName'] ?? '',
      startTime: DateTime.parse(json['startTime'] as String).toLocal(),
      status: json['status'] ?? '',
      priceEtb: numToDouble(json['priceEtb']),
      depositEtb: numToDouble(json['depositEtb']),
      depositPaid: json['depositPaid'] == true,
      requiresPayment: json['requiresPayment'] == true,
    );
  }
}

class PaymentInitiation {
  final String txRef;
  final String checkoutUrl;
  final String status;
  final double amountEtb;
  final bool deposit;

  PaymentInitiation({
    required this.txRef,
    required this.checkoutUrl,
    required this.status,
    required this.amountEtb,
    this.deposit = false,
  });

  factory PaymentInitiation.fromJson(Map<String, dynamic> json) {
    return PaymentInitiation(
      txRef: json['txRef'] ?? '',
      checkoutUrl: json['checkoutUrl'] ?? '',
      status: json['status'] ?? '',
      amountEtb: numToDouble(json['amountEtb']),
      deposit: json['deposit'] == true,
    );
  }
}

class WaitlistOffer {
  final String waitlistEntryId;
  final String branchId;
  final String branchName;
  final DateTime offeredStartTime;
  final DateTime? offeredEndTime;
  final String barberId;
  final String barberName;
  final String serviceId;
  final String serviceName;
  final double priceEtb;
  final double depositEtb;
  final String status;
  final DateTime? expiresAt;

  WaitlistOffer({
    required this.waitlistEntryId,
    required this.branchId,
    required this.branchName,
    required this.offeredStartTime,
    this.offeredEndTime,
    required this.barberId,
    required this.barberName,
    required this.serviceId,
    required this.serviceName,
    required this.priceEtb,
    this.depositEtb = 0,
    required this.status,
    this.expiresAt,
  });

  factory WaitlistOffer.fromJson(Map<String, dynamic> json) {
    return WaitlistOffer(
      waitlistEntryId: json['waitlistEntryId']?.toString() ?? '',
      branchId: json['branchId']?.toString() ?? '',
      branchName: json['branchName'] ?? '',
      offeredStartTime: DateTime.parse(json['offeredStartTime'] as String).toLocal(),
      offeredEndTime: json['offeredEndTime'] != null
          ? DateTime.parse(json['offeredEndTime'] as String).toLocal()
          : null,
      barberId: json['barberId']?.toString() ?? '',
      barberName: json['barberName'] ?? '',
      serviceId: json['serviceId']?.toString() ?? '',
      serviceName: json['serviceName'] ?? '',
      priceEtb: numToDouble(json['priceEtb']),
      depositEtb: numToDouble(json['depositEtb']),
      status: json['status'] ?? '',
      expiresAt: json['expiresAt'] != null
          ? DateTime.parse(json['expiresAt'] as String).toLocal()
          : null,
    );
  }
}

class BranchOverview {
  final String id;
  final String name;
  final String area;
  final int chairsCount;
  final double todayRevenueEtb;
  final int appointmentsToday;
  final int completedToday;
  final int queueSize;

  BranchOverview({
    required this.id,
    required this.name,
    required this.area,
    required this.chairsCount,
    required this.todayRevenueEtb,
    required this.appointmentsToday,
    required this.completedToday,
    required this.queueSize,
  });

  factory BranchOverview.fromJson(Map<String, dynamic> json) {
    return BranchOverview(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      area: json['area'] ?? '',
      chairsCount: json['chairsCount'] ?? 0,
      todayRevenueEtb: numToDouble(json['todayRevenueEtb']),
      appointmentsToday: json['appointmentsToday'] ?? 0,
      completedToday: json['completedToday'] ?? 0,
      queueSize: json['queueSize'] ?? 0,
    );
  }
}

class OrganizationOverview {
  final double totalRevenueEtb;
  final int totalBookings;
  final List<BranchOverview> branches;

  OrganizationOverview({
    required this.totalRevenueEtb,
    required this.totalBookings,
    required this.branches,
  });

  factory OrganizationOverview.fromJson(Map<String, dynamic> json) {
    return OrganizationOverview(
      totalRevenueEtb: numToDouble(json['totalRevenueEtb']),
      totalBookings: json['totalBookings'] ?? 0,
      branches: (json['branches'] as List<dynamic>? ?? [])
          .map((b) => BranchOverview.fromJson(b as Map<String, dynamic>))
          .toList(),
    );
  }
}

class BarberStatus {
  final String barberId;
  final String name;
  final String currentStatus;
  final String? currentCustomerName;

  BarberStatus({
    required this.barberId,
    required this.name,
    required this.currentStatus,
    this.currentCustomerName,
  });

  factory BarberStatus.fromJson(Map<String, dynamic> json) {
    return BarberStatus(
      barberId: json['barberId'] ?? '',
      name: json['name'] ?? '',
      currentStatus: json['currentStatus'] ?? 'OFF',
      currentCustomerName: json['currentCustomerName'],
    );
  }
}

class LiveShopStatus {
  final String branchName;
  final int totalChairs;
  final int activeChairs;
  final List<BarberStatus> barbers;
  final List<QueueItem> queue;
  final double todayRevenueEtb;
  final int completedToday;

  LiveShopStatus({
    required this.branchName,
    required this.totalChairs,
    required this.activeChairs,
    required this.barbers,
    required this.queue,
    required this.todayRevenueEtb,
    required this.completedToday,
  });

  factory LiveShopStatus.fromJson(Map<String, dynamic> json) {
    return LiveShopStatus(
      branchName: json['branchName'] ?? '',
      totalChairs: json['totalChairs'] ?? 0,
      activeChairs: json['activeChairs'] ?? 0,
      barbers: (json['barbers'] as List<dynamic>? ?? [])
          .map((b) => BarberStatus.fromJson(b as Map<String, dynamic>))
          .toList(),
      queue: (json['queue'] as List<dynamic>? ?? [])
          .map((q) => QueueItem.fromJson(q as Map<String, dynamic>))
          .toList(),
      todayRevenueEtb: numToDouble(json['todayRevenueEtb']),
      completedToday: json['completedToday'] ?? 0,
    );
  }

  int get waitingCount => queue.where((q) => q.status == 'WAITING' || q.status == 'NOTIFIED').length;

  int? estimatedWaitForPosition(int position) {
    if (position <= 0) return 0;
    final waiting = queue.where((q) => q.status == 'WAITING' || q.status == 'NOTIFIED').toList();
    if (position > waiting.length) return null;
    return waiting[position - 1].estimatedWaitMinutes;
  }

  LiveShopStatus copyWith({List<QueueItem>? queue}) {
    return LiveShopStatus(
      branchName: branchName,
      totalChairs: totalChairs,
      activeChairs: activeChairs,
      barbers: barbers,
      queue: queue ?? this.queue,
      todayRevenueEtb: todayRevenueEtb,
      completedToday: completedToday,
    );
  }
}

class LoyaltySummary {
  final String? id;
  final String customerId;
  final String barberId;
  final String barberName;
  final int pointsBalance;
  final int pointsEarned;
  final String vipTier;
  final int pointsToNextTier;
  final String nextRewardHint;

  LoyaltySummary({
    this.id,
    required this.customerId,
    required this.barberId,
    required this.barberName,
    required this.pointsBalance,
    this.pointsEarned = 0,
    required this.vipTier,
    required this.pointsToNextTier,
    required this.nextRewardHint,
  });

  factory LoyaltySummary.fromJson(Map<String, dynamic> json) {
    return LoyaltySummary(
      id: json['id'],
      customerId: json['customerId'] ?? '',
      barberId: json['barberId'] ?? '',
      barberName: json['barberName'] ?? '',
      pointsBalance: json['pointsBalance'] ?? 0,
      pointsEarned: json['pointsEarned'] ?? 0,
      vipTier: json['vipTier'] ?? 'STANDARD',
      pointsToNextTier: json['pointsToNextTier'] ?? 0,
      nextRewardHint: json['nextRewardHint'] ?? '',
    );
  }
}

class QueueItem {
  final String id;
  final String customerName;
  final String customerPhone;
  final int queueNumber;
  final int priority;
  final String status;
  final int estimatedWaitMinutes;
  final int? version;
  final String? barberId;

  QueueItem({
    required this.id,
    required this.customerName,
    required this.customerPhone,
    required this.queueNumber,
    this.priority = 0,
    required this.status,
    required this.estimatedWaitMinutes,
    this.version,
    this.barberId,
  });

  factory QueueItem.fromJson(Map<String, dynamic> json) {
    return QueueItem(
      id: json['id'] ?? '',
      customerName: json['customerName'] ?? '',
      customerPhone: json['customerPhone'] ?? '',
      queueNumber: json['queueNumber'] ?? 0,
      priority: json['priority'] ?? 0,
      status: json['status'] ?? 'WAITING',
      estimatedWaitMinutes: json['estimatedWaitMinutes'] ?? 15,
      version: json['version'] is int ? json['version'] as int : int.tryParse('${json['version'] ?? ''}'),
      barberId: json['barberId']?.toString(),
    );
  }
}

class QueueSnapshot {
  final String branchId;
  final int sequence;
  final String? updatedAt;
  final int count;
  final List<QueueItem> items;

  QueueSnapshot({
    required this.branchId,
    required this.sequence,
    this.updatedAt,
    required this.count,
    required this.items,
  });

  factory QueueSnapshot.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return QueueSnapshot(
      branchId: json['branchId']?.toString() ?? '',
      sequence: json['sequence'] is int
          ? json['sequence'] as int
          : int.tryParse('${json['sequence'] ?? 0}') ?? 0,
      updatedAt: json['updatedAt']?.toString(),
      count: json['count'] is int ? json['count'] as int : rawItems.length,
      items: rawItems.map((q) => QueueItem.fromJson(q as Map<String, dynamic>)).toList(),
    );
  }
}

class MembershipPlan {
  final String id;
  final String name;
  final double monthlyPriceEtb;
  final int haircutsAllowed;
  final int beardTrimsAllowed;
  final double productDiscountPct;

  MembershipPlan({
    required this.id,
    required this.name,
    required this.monthlyPriceEtb,
    required this.haircutsAllowed,
    required this.beardTrimsAllowed,
    required this.productDiscountPct,
  });

  factory MembershipPlan.fromJson(Map<String, dynamic> json) {
    return MembershipPlan(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      monthlyPriceEtb: numToDouble(json['monthlyPriceEtb']),
      haircutsAllowed: json['haircutsAllowed'] ?? 0,
      beardTrimsAllowed: json['beardTrimsAllowed'] ?? 0,
      productDiscountPct: numToDouble(json['productDiscountPct']),
    );
  }
}

class CustomerMembershipSummary {
  final String id;
  final String membershipId;
  final String planName;
  final int remainingHaircuts;
  final int remainingBeardTrims;
  final DateTime? expiresAt;
  final String status;
  final double productDiscountPct;

  CustomerMembershipSummary({
    required this.id,
    required this.membershipId,
    required this.planName,
    required this.remainingHaircuts,
    required this.remainingBeardTrims,
    this.expiresAt,
    required this.status,
    required this.productDiscountPct,
  });

  factory CustomerMembershipSummary.fromJson(Map<String, dynamic> json) {
    return CustomerMembershipSummary(
      id: json['id'] ?? '',
      membershipId: json['membershipId'] ?? '',
      planName: json['planName'] ?? '',
      remainingHaircuts: json['remainingHaircuts'] ?? 0,
      remainingBeardTrims: json['remainingBeardTrims'] ?? 0,
      expiresAt: json['expiresAt'] != null ? DateTime.tryParse(json['expiresAt']) : null,
      status: json['status'] ?? 'ACTIVE',
      productDiscountPct: numToDouble(json['productDiscountPct']),
    );
  }
}

class ReviewSummary {
  final String id;
  final String appointmentId;
  final String barberId;
  final String barberName;
  final String customerName;
  final int haircutRating;
  final int cleanlinessRating;
  final int waitTimeRating;
  final double overallRating;
  final String? comment;
  final String? ownerResponse;
  final String? status;
  final String? createdAt;

  ReviewSummary({
    required this.id,
    required this.appointmentId,
    required this.barberId,
    required this.barberName,
    required this.customerName,
    required this.haircutRating,
    required this.cleanlinessRating,
    required this.waitTimeRating,
    required this.overallRating,
    this.comment,
    this.ownerResponse,
    this.status,
    this.createdAt,
  });

  factory ReviewSummary.fromJson(Map<String, dynamic> json) {
    return ReviewSummary(
      id: json['id']?.toString() ?? '',
      appointmentId: json['appointmentId']?.toString() ?? '',
      barberId: json['barberId']?.toString() ?? '',
      barberName: json['barberName'] ?? '',
      customerName: json['customerName'] ?? '',
      haircutRating: json['haircutRating'] ?? 0,
      cleanlinessRating: json['cleanlinessRating'] ?? 0,
      waitTimeRating: json['waitTimeRating'] ?? 0,
      overallRating: numToDouble(json['overallRating']),
      comment: json['comment'],
      ownerResponse: json['ownerResponse'],
      status: json['status']?.toString(),
      createdAt: json['createdAt']?.toString(),
    );
  }
}

class DiscoveryBranch {
  final String id;
  final String name;
  final String area;
  final String locationCity;
  final int chairsCount;
  final double? latitude;
  final double? longitude;
  final double distanceKm;
  final int barberCount;
  final String qrBookingUrl;
  final double averageRating;
  final double minPriceEtb;

  DiscoveryBranch({
    required this.id,
    required this.name,
    required this.area,
    required this.locationCity,
    required this.chairsCount,
    this.latitude,
    this.longitude,
    required this.distanceKm,
    required this.barberCount,
    required this.qrBookingUrl,
    this.averageRating = 0,
    this.minPriceEtb = 0,
  });

  factory DiscoveryBranch.fromJson(Map<String, dynamic> json) {
    return DiscoveryBranch(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      area: json['area'] ?? '',
      locationCity: json['locationCity'] ?? '',
      chairsCount: json['chairsCount'] ?? 0,
      latitude: json['latitude'] != null ? numToDouble(json['latitude']) : null,
      longitude: json['longitude'] != null ? numToDouble(json['longitude']) : null,
      distanceKm: numToDouble(json['distanceKm']),
      barberCount: json['barberCount'] ?? 0,
      qrBookingUrl: json['qrBookingUrl'] ?? '',
      averageRating: numToDouble(json['averageRating']),
      minPriceEtb: numToDouble(json['minPriceEtb']),
    );
  }
}

class NotificationLog {
  final String id;
  final String recipientPhone;
  final String channel;
  final String messageType;
  final String payload;
  final String status;
  final String? sentAt;

  NotificationLog({
    required this.id,
    required this.recipientPhone,
    required this.channel,
    required this.messageType,
    required this.payload,
    required this.status,
    this.sentAt,
  });

  factory NotificationLog.fromJson(Map<String, dynamic> json) {
    return NotificationLog(
      id: json['id']?.toString() ?? '',
      recipientPhone: json['recipientPhone'] ?? '',
      channel: json['channel'] ?? '',
      messageType: json['messageType'] ?? '',
      payload: json['payload'] ?? '',
      status: json['status'] ?? '',
      sentAt: json['sentAt']?.toString(),
    );
  }
}

class Supplier {
  final String id;
  final String name;
  final String? contactName;
  final String phone;
  final String? email;

  Supplier({
    required this.id,
    required this.name,
    this.contactName,
    required this.phone,
    this.email,
  });

  factory Supplier.fromJson(Map<String, dynamic> json) {
    return Supplier(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      contactName: json['contactName'],
      phone: json['phone'] ?? '',
      email: json['email'],
    );
  }
}

class PurchaseOrder {
  final String id;
  final String branchId;
  final String branchName;
  final String supplierId;
  final String supplierName;
  final String inventoryItemId;
  final String inventoryItemName;
  final int quantityOrdered;
  final double unitCostEtb;
  final double totalCostEtb;
  final String status;
  final String? createdAt;
  final String? receivedAt;

  PurchaseOrder({
    required this.id,
    required this.branchId,
    required this.branchName,
    required this.supplierId,
    required this.supplierName,
    required this.inventoryItemId,
    required this.inventoryItemName,
    required this.quantityOrdered,
    required this.unitCostEtb,
    required this.totalCostEtb,
    required this.status,
    this.createdAt,
    this.receivedAt,
  });

  factory PurchaseOrder.fromJson(Map<String, dynamic> json) {
    final branch = json['branch'] as Map<String, dynamic>?;
    final supplier = json['supplier'] as Map<String, dynamic>?;
    final item = json['inventoryItem'] as Map<String, dynamic>?;
    return PurchaseOrder(
      id: json['id']?.toString() ?? '',
      branchId: branch?['id']?.toString() ?? json['branchId']?.toString() ?? '',
      branchName: branch?['name'] ?? '',
      supplierId: supplier?['id']?.toString() ?? json['supplierId']?.toString() ?? '',
      supplierName: supplier?['name'] ?? '',
      inventoryItemId: item?['id']?.toString() ?? json['inventoryItemId']?.toString() ?? '',
      inventoryItemName: item?['name'] ?? '',
      quantityOrdered: json['quantityOrdered'] ?? 0,
      unitCostEtb: numToDouble(json['unitCostEtb']),
      totalCostEtb: numToDouble(json['totalCostEtb']),
      status: json['status'] ?? 'ORDERED',
      createdAt: json['createdAt']?.toString(),
      receivedAt: json['receivedAt']?.toString(),
    );
  }
}

class SaasPlan {
  final String id;
  final String name;
  final int maxBranches;
  final int maxBarbers;
  final double monthlyPriceEtb;

  SaasPlan({
    required this.id,
    required this.name,
    required this.maxBranches,
    required this.maxBarbers,
    required this.monthlyPriceEtb,
  });

  factory SaasPlan.fromJson(Map<String, dynamic> json) {
    return SaasPlan(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      maxBranches: json['maxBranches'] ?? 0,
      maxBarbers: json['maxBarbers'] ?? 0,
      monthlyPriceEtb: numToDouble(json['monthlyPriceEtb']),
    );
  }
}

class PriceQuote {
  final String serviceName;
  final double basePriceEtb;
  final double finalPriceEtb;
  final String pricingReason;

  PriceQuote({
    required this.serviceName,
    required this.basePriceEtb,
    required this.finalPriceEtb,
    required this.pricingReason,
  });

  double get surchargeEtb => finalPriceEtb - basePriceEtb;

  factory PriceQuote.fromJson(Map<String, dynamic> json) {
    return PriceQuote(
      serviceName: json['serviceName'] ?? '',
      basePriceEtb: numToDouble(json['basePriceEtb']),
      finalPriceEtb: numToDouble(json['finalPriceEtb']),
      pricingReason: json['pricingReason'] ?? 'NORMAL',
    );
  }

  String get reasonLabel {
    switch (pricingReason) {
      case 'WEEKEND_PEAK':
        return 'Weekend peak surcharge';
      case 'VIP_BARBER_PREMIUM':
        return 'VIP barber premium';
      default:
        return 'Standard pricing';
    }
  }
}

class WaitlistEntry {
  final String? waitlistEntryId;
  final String? notifiedCustomerName;
  final String? notifiedCustomerPhone;
  final String status;

  WaitlistEntry({
    this.waitlistEntryId,
    this.notifiedCustomerName,
    this.notifiedCustomerPhone,
    required this.status,
  });

  factory WaitlistEntry.fromJson(Map<String, dynamic> json) {
    return WaitlistEntry(
      waitlistEntryId: json['waitlistEntryId']?.toString(),
      notifiedCustomerName: json['notifiedCustomerName'],
      notifiedCustomerPhone: json['notifiedCustomerPhone'],
      status: json['status'] ?? 'WAITING',
    );
  }
}

class LoyaltyRedemption {
  final bool applied;
  final int pointsRedeemed;
  final double discountEtb;
  final int remainingBalance;

  LoyaltyRedemption({
    required this.applied,
    required this.pointsRedeemed,
    required this.discountEtb,
    required this.remainingBalance,
  });

  factory LoyaltyRedemption.fromJson(Map<String, dynamic> json) {
    return LoyaltyRedemption(
      applied: json['applied'] ?? false,
      pointsRedeemed: json['pointsRedeemed'] ?? 0,
      discountEtb: numToDouble(json['discountEtb']),
      remainingBalance: json['remainingBalance'] ?? 0,
    );
  }
}

class StyleRecommendation {
  final String styleName;
  final int matchPercentage;
  final String description;
  final String recommendedBarber;
  final String? recommendedBarberId;
  final String imageUrl;
  final List<String> reasons;

  StyleRecommendation({
    required this.styleName,
    required this.matchPercentage,
    required this.description,
    required this.recommendedBarber,
    this.recommendedBarberId,
    required this.imageUrl,
    this.reasons = const [],
  });

  factory StyleRecommendation.fromJson(Map<String, dynamic> json) {
    return StyleRecommendation(
      styleName: json['styleName'] ?? '',
      matchPercentage: json['matchPercentage'] ?? 0,
      description: json['description'] ?? '',
      recommendedBarber: json['recommendedBarber'] ?? '',
      recommendedBarberId: json['recommendedBarberId']?.toString(),
      imageUrl: json['imageUrl'] ?? '',
      reasons: (json['reasons'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
    );
  }
}

class CustomerPassport {
  final String customerId;
  final String fullName;
  final String? faceShape;
  final String? hairType;
  final String? preferredStyle;
  final String? maintenanceLevel;
  final List<StyleRecommendation> recommendations;

  CustomerPassport({
    required this.customerId,
    required this.fullName,
    this.faceShape,
    this.hairType,
    this.preferredStyle,
    this.maintenanceLevel,
    this.recommendations = const [],
  });

  factory CustomerPassport.fromJson(Map<String, dynamic> json) {
    return CustomerPassport(
      customerId: json['customerId']?.toString() ?? '',
      fullName: json['fullName'] ?? '',
      faceShape: json['faceShape'] as String?,
      hairType: json['hairType'] as String?,
      preferredStyle: json['preferredStyle'] as String?,
      maintenanceLevel: json['maintenanceLevel'] as String?,
      recommendations: (json['recommendations'] as List<dynamic>?)
              ?.map((e) => StyleRecommendation.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}

class AppointmentSummary {
  final String id;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String serviceName;
  final int durationMinutes;
  final double servicePriceEtb;
  final DateTime? startTime;
  final String status;
  final String? notes;
  final String? barberId;
  final String? barberName;

  final DateTime? scheduledStart;
  final DateTime? scheduledEnd;
  final DateTime? actualArrival;
  final DateTime? actualStart;
  final DateTime? actualEnd;
  final DateTime? estimatedStart;
  final DateTime? estimatedEnd;
  final int delayMinutes;
  final int bufferMinutes;
  final String? delayStatus;
  final String? statusDetail;

  AppointmentSummary({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.serviceName,
    required this.durationMinutes,
    required this.servicePriceEtb,
    this.startTime,
    required this.status,
    this.notes,
    this.barberId,
    this.barberName,
    this.scheduledStart,
    this.scheduledEnd,
    this.actualArrival,
    this.actualStart,
    this.actualEnd,
    this.estimatedStart,
    this.estimatedEnd,
    this.delayMinutes = 0,
    this.bufferMinutes = 5,
    this.delayStatus,
    this.statusDetail,
  });

  factory AppointmentSummary.fromJson(Map<String, dynamic> json) {
    final st = json['startTime'] != null ? DateTime.tryParse(json['startTime']) : (json['scheduledStart'] != null ? DateTime.tryParse(json['scheduledStart']) : null);
    return AppointmentSummary(
      id: json['id'] ?? json['appointmentId'] ?? '',
      customerId: json['customerId'] ?? '',
      customerName: json['customerName'] ?? '',
      customerPhone: json['customerPhone'] ?? '',
      serviceName: json['serviceName'] ?? '',
      durationMinutes: json['durationMinutes'] ?? 25,
      servicePriceEtb: numToDouble(json['servicePriceEtb']),
      startTime: st,
      status: json['status'] ?? 'BOOKED',
      notes: json['notes'],
      barberId: json['barberId'],
      barberName: json['barberName'],
      scheduledStart: st,
      scheduledEnd: json['scheduledEnd'] != null ? DateTime.tryParse(json['scheduledEnd']) : null,
      actualArrival: json['actualArrival'] != null ? DateTime.tryParse(json['actualArrival']) : null,
      actualStart: json['actualStart'] != null ? DateTime.tryParse(json['actualStart']) : null,
      actualEnd: json['actualEnd'] != null ? DateTime.tryParse(json['actualEnd']) : null,
      estimatedStart: json['estimatedStart'] != null ? DateTime.tryParse(json['estimatedStart']) : st,
      estimatedEnd: json['estimatedEnd'] != null ? DateTime.tryParse(json['estimatedEnd']) : null,
      delayMinutes: json['delayMinutes'] ?? 0,
      bufferMinutes: json['bufferMinutes'] ?? 5,
      delayStatus: json['delayStatus'],
      statusDetail: json['statusDetail'],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'customerId': customerId,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'serviceName': serviceName,
        'durationMinutes': durationMinutes,
        'servicePriceEtb': servicePriceEtb,
        'startTime': startTime?.toIso8601String(),
        'status': status,
        'notes': notes,
        'barberId': barberId,
        'barberName': barberName,
        'scheduledStart': scheduledStart?.toIso8601String(),
        'scheduledEnd': scheduledEnd?.toIso8601String(),
        'actualArrival': actualArrival?.toIso8601String(),
        'actualStart': actualStart?.toIso8601String(),
        'actualEnd': actualEnd?.toIso8601String(),
        'estimatedStart': estimatedStart?.toIso8601String(),
        'estimatedEnd': estimatedEnd?.toIso8601String(),
        'delayMinutes': delayMinutes,
        'bufferMinutes': bufferMinutes,
        'delayStatus': delayStatus,
        'statusDetail': statusDetail,
      };


  String get displayTime {
    if (startTime == null) return '--:--';
    final h = startTime!.hour.toString().padLeft(2, '0');
    final m = startTime!.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get nextActionLabel {
    switch (status) {
      case 'BOOKED':
      case 'PENDING_PAYMENT':
        return 'MARK CUSTOMER ARRIVED';
      case 'ARRIVED':
        return 'START SERVICE';
      case 'IN_SERVICE':
        return 'COMPLETE SERVICE';
      default:
        return 'NEXT CUSTOMER';
    }
  }

  String? get nextStatus {
    switch (status) {
      case 'BOOKED':
      case 'PENDING_PAYMENT':
        return 'ARRIVED';
      case 'ARRIVED':
        return 'IN_SERVICE';
      default:
        return null;
    }
  }

  bool get requiresCheckout => status == 'IN_SERVICE';
}

class CompleteServiceResult {
  final String appointmentId;
  final String status;
  final String? posOrderId;
  final double subtotalEtb;
  final double discountEtb;
  final double tipEtb;
  final double totalEtb;
  final String paymentMethod;
  final double barberCommissionEtb;
  final int loyaltyPointsEarned;
  final int loyaltyBalance;
  final String loyaltyTier;
  final bool membershipCreditApplied;
  final String? membershipCreditType;
  final String message;
  final String? haircutHistoryId;

  CompleteServiceResult({
    required this.appointmentId,
    required this.status,
    this.posOrderId,
    required this.subtotalEtb,
    required this.discountEtb,
    required this.tipEtb,
    required this.totalEtb,
    required this.paymentMethod,
    required this.barberCommissionEtb,
    this.loyaltyPointsEarned = 0,
    this.loyaltyBalance = 0,
    this.loyaltyTier = 'STANDARD',
    this.membershipCreditApplied = false,
    this.membershipCreditType,
    required this.message,
    this.haircutHistoryId,
  });

  factory CompleteServiceResult.fromJson(Map<String, dynamic> json) {
    return CompleteServiceResult(
      appointmentId: json['appointmentId']?.toString() ?? '',
      status: json['status'] ?? '',
      posOrderId: json['posOrderId']?.toString(),
      subtotalEtb: numToDouble(json['subtotalEtb']),
      discountEtb: numToDouble(json['discountEtb']),
      tipEtb: numToDouble(json['tipEtb']),
      totalEtb: numToDouble(json['totalEtb']),
      paymentMethod: json['paymentMethod'] ?? '',
      barberCommissionEtb: numToDouble(json['barberCommissionEtb']),
      loyaltyPointsEarned: json['loyaltyPointsEarned'] ?? 0,
      loyaltyBalance: json['loyaltyBalance'] ?? 0,
      loyaltyTier: json['loyaltyTier'] ?? 'STANDARD',
      membershipCreditApplied: json['membershipCreditApplied'] ?? false,
      membershipCreditType: json['membershipCreditType'],
      message: json['message'] ?? '',
      haircutHistoryId: json['haircutHistoryId']?.toString(),
    );
  }
}

class HaircutHistoryItem {
  final String id;
  final String serviceName;
  final String guardSides;
  final String neckline;
  final String beardNotes;
  final String customNotes;
  final List<String> photoUrls;
  final String createdAt;
  final String? barberId;
  final String? barberName;

  HaircutHistoryItem({
    required this.id,
    required this.serviceName,
    required this.guardSides,
    required this.neckline,
    required this.beardNotes,
    required this.customNotes,
    required this.photoUrls,
    required this.createdAt,
    this.barberId,
    this.barberName,
  });

  factory HaircutHistoryItem.fromJson(Map<String, dynamic> json) {
    final barber = json['barber'];
    return HaircutHistoryItem(
      id: json['id']?.toString() ?? '',
      serviceName: json['serviceName'] ?? '',
      guardSides: json['guardSides'] ?? '',
      neckline: json['neckline'] ?? '',
      beardNotes: json['beardNotes'] ?? '',
      customNotes: json['customNotes'] ?? '',
      photoUrls: List<String>.from(json['photoUrls'] ?? []),
      createdAt: json['createdAt']?.toString() ?? '',
      barberId: json['barberId']?.toString() ?? (barber is Map ? barber['id']?.toString() : null),
      barberName: json['barberName'] ?? (barber is Map ? barber['fullName'] as String? : null),
    );
  }
}

class ManualPaymentSubmission {
  final String id;
  final String senderName;
  final String senderPhone;
  final String paymentMethod;
  final String transactionReference;
  final double amountEtb;
  /// SUBMITTED, VERIFYING, VERIFIED, REJECTED
  final String status;
  final String? appointmentId;
  final DateTime? appointmentStart;
  final String? serviceName;
  final String? verifierNotes;
  final DateTime? createdAt;
  final DateTime? verifiedAt;

  ManualPaymentSubmission({
    required this.id,
    required this.senderName,
    required this.senderPhone,
    required this.paymentMethod,
    required this.transactionReference,
    required this.amountEtb,
    required this.status,
    this.appointmentId,
    this.appointmentStart,
    this.serviceName,
    this.verifierNotes,
    this.createdAt,
    this.verifiedAt,
  });

  bool get isPending => status == 'SUBMITTED' || status == 'VERIFYING';
  bool get isVerified => status == 'VERIFIED';
  bool get isRejected => status == 'REJECTED';

  static DateTime? _date(dynamic v) => v is String && v.isNotEmpty ? DateTime.tryParse(v)?.toLocal() : null;

  factory ManualPaymentSubmission.fromJson(Map<String, dynamic> json) {
    return ManualPaymentSubmission(
      id: json['id'] ?? '',
      senderName: json['senderName'] ?? '',
      senderPhone: json['senderPhone'] ?? '',
      paymentMethod: json['paymentMethod'] ?? '',
      transactionReference: json['transactionReference'] ?? '',
      amountEtb: numToDouble(json['amountEtb']),
      status: json['status'] ?? 'SUBMITTED',
      appointmentId: json['appointmentId']?.toString(),
      appointmentStart: _date(json['appointmentStart']),
      serviceName: json['serviceName'] as String?,
      verifierNotes: json['verifierNotes'] as String?,
      createdAt: _date(json['createdAt']),
      verifiedAt: _date(json['verifiedAt']),
    );
  }
}

class InventoryItemSummary {
  final String id;
  final String name;
  final String category;
  final int quantity;
  final String unit;
  final int minThreshold;
  final double priceEtb;
  final bool lowStock;

  InventoryItemSummary({
    required this.id,
    required this.name,
    required this.category,
    required this.quantity,
    required this.unit,
    required this.minThreshold,
    required this.priceEtb,
    required this.lowStock,
  });

  factory InventoryItemSummary.fromJson(Map<String, dynamic> json) {
    return InventoryItemSummary(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      category: json['category'] ?? '',
      quantity: json['quantity'] ?? 0,
      unit: json['unit'] ?? '',
      minThreshold: json['minThreshold'] ?? 0,
      priceEtb: numToDouble(json['priceEtb']),
      lowStock: json['lowStock'] ?? false,
    );
  }
}

class StaffPayoutReport {
  final String barberId;
  final String barberName;
  final String compensationType;
  final double totalRevenueGenerated;
  final double calculatedPayout;
  final double shopNetShare;

  StaffPayoutReport({
    required this.barberId,
    required this.barberName,
    required this.compensationType,
    required this.totalRevenueGenerated,
    required this.calculatedPayout,
    this.shopNetShare = 0,
  });

  factory StaffPayoutReport.fromJson(Map<String, dynamic> json) {
    return StaffPayoutReport(
      barberId: json['barberId']?.toString() ?? '',
      barberName: json['barberName'] ?? '',
      compensationType: json['compensationType'] ?? '',
      totalRevenueGenerated: numToDouble(json['totalRevenueGenerated']),
      calculatedPayout: numToDouble(json['calculatedPayout']),
      shopNetShare: numToDouble(json['shopNetShare']),
    );
  }
}

class OrgSettings {
  final String organizationId;
  final Map<String, String> values;

  OrgSettings({required this.organizationId, required this.values});

  factory OrgSettings.fromJson(Map<String, dynamic> json) {
    return OrgSettings(
      organizationId: json['organizationId']?.toString() ?? '',
      values: (json['values'] as Map<String, dynamic>? ?? {}).map((k, v) => MapEntry(k, v.toString())),
    );
  }
}

class BranchHoliday {
  final String id;
  final String name;
  final DateTime holidayDate;

  BranchHoliday({required this.id, required this.name, required this.holidayDate});

  factory BranchHoliday.fromJson(Map<String, dynamic> json) {
    return BranchHoliday(
      id: json['id']?.toString() ?? '',
      name: json['name'] ?? '',
      holidayDate: DateTime.parse(json['holidayDate'].toString()),
    );
  }
}

class BarberScheduleBreak {
  final String id;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final String? label;

  BarberScheduleBreak({
    required this.id,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    this.label,
  });

  factory BarberScheduleBreak.fromJson(Map<String, dynamic> json) {
    String fmt(dynamic value) {
      if (value == null) return '08:00';
      final s = value.toString();
      return s.length >= 5 ? s.substring(0, 5) : s;
    }

    return BarberScheduleBreak(
      id: json['id']?.toString() ?? '',
      dayOfWeek: json['dayOfWeek'] ?? 1,
      startTime: fmt(json['startTime']),
      endTime: fmt(json['endTime']),
      label: json['label'],
    );
  }
}

class BarberTimeOff {
  final String id;
  final DateTime startDate;
  final DateTime endDate;
  final String? reason;

  BarberTimeOff({
    required this.id,
    required this.startDate,
    required this.endDate,
    this.reason,
  });

  factory BarberTimeOff.fromJson(Map<String, dynamic> json) {
    return BarberTimeOff(
      id: json['id']?.toString() ?? '',
      startDate: DateTime.parse(json['startDate'].toString()),
      endDate: DateTime.parse(json['endDate'].toString()),
      reason: json['reason'],
    );
  }
}

class ErpPermissionOption {
  final String code;
  final String module;
  final String label;
  final String description;

  ErpPermissionOption({
    required this.code,
    required this.module,
    required this.label,
    this.description = '',
  });

  factory ErpPermissionOption.fromJson(Map<String, dynamic> json) {
    return ErpPermissionOption(
      code: json['code'] ?? '',
      module: json['module'] ?? '',
      label: json['label'] ?? '',
      description: json['description'] ?? '',
    );
  }
}

class ErpSubscriptionSummary {
  final String planName;
  final String status;
  final int activeBranches;
  final int maxBranches;
  final int activeBarbers;
  final int maxBarbers;

  ErpSubscriptionSummary({
    required this.planName,
    required this.status,
    required this.activeBranches,
    required this.maxBranches,
    required this.activeBarbers,
    required this.maxBarbers,
  });

  bool get atBranchLimit => maxBranches > 0 && activeBranches >= maxBranches;

  bool get atBarberLimit => maxBarbers > 0 && activeBarbers >= maxBarbers;

  factory ErpSubscriptionSummary.fromJson(Map<String, dynamic> json) {
    return ErpSubscriptionSummary(
      planName: json['planName'] ?? '',
      status: json['status'] ?? 'ACTIVE',
      activeBranches: json['activeBranches'] ?? 0,
      maxBranches: json['maxBranches'] ?? 0,
      activeBarbers: json['activeBarbers'] ?? 0,
      maxBarbers: json['maxBarbers'] ?? 0,
    );
  }
}

class ErpContext {
  final String organizationId;
  final String organizationName;
  final ErpUserSummary? currentUser;
  final List<String> permissions;
  final List<ErpRoleSummary> roles;
  final List<BranchOption> branches;
  final List<ErpPermissionOption> permissionCatalog;
  final ErpSubscriptionSummary? subscription;

  ErpContext({
    required this.organizationId,
    required this.organizationName,
    this.currentUser,
    this.permissions = const [],
    this.roles = const [],
    this.branches = const [],
    this.permissionCatalog = const [],
    this.subscription,
  });

  factory ErpContext.fromJson(Map<String, dynamic> json) {
    final org = json['organization'] as Map<String, dynamic>? ?? {};
    return ErpContext(
      organizationId: org['id']?.toString() ?? '',
      organizationName: org['name'] ?? '',
      currentUser: json['currentUser'] != null
          ? ErpUserSummary.fromJson(json['currentUser'] as Map<String, dynamic>)
          : null,
      permissions: (json['permissions'] as List<dynamic>? ?? []).map((p) => p.toString()).toList(),
      roles: (json['roles'] as List<dynamic>? ?? [])
          .map((r) => ErpRoleSummary.fromJson(r as Map<String, dynamic>))
          .toList(),
      branches: (json['branches'] as List<dynamic>? ?? [])
          .map((b) => BranchOption.fromJson(b as Map<String, dynamic>))
          .toList(),
      permissionCatalog: (json['permissionCatalog'] as List<dynamic>? ?? [])
          .map((p) => ErpPermissionOption.fromJson(p as Map<String, dynamic>))
          .toList(),
      subscription: json['subscription'] != null
          ? ErpSubscriptionSummary.fromJson(json['subscription'] as Map<String, dynamic>)
          : null,
    );
  }
}

class CrmCustomerProfile {
  final String id;
  final String fullName;
  final String phone;
  final int totalVisits;
  final double averageSpendEtb;
  final double lifetimeValueEtb;
  final String? favoriteBarberName;
  final String segment;
  final String loyaltyTier;
  final int loyaltyPoints;
  final DateTime? lastVisitAt;

  CrmCustomerProfile({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.totalVisits,
    required this.averageSpendEtb,
    required this.lifetimeValueEtb,
    this.favoriteBarberName,
    required this.segment,
    required this.loyaltyTier,
    required this.loyaltyPoints,
    this.lastVisitAt,
  });

  factory CrmCustomerProfile.fromJson(Map<String, dynamic> json) {
    return CrmCustomerProfile(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName'] ?? '',
      phone: json['phone'] ?? '',
      totalVisits: json['totalVisits'] ?? 0,
      averageSpendEtb: numToDouble(json['averageSpendEtb']),
      lifetimeValueEtb: numToDouble(json['lifetimeValueEtb']),
      favoriteBarberName: json['favoriteBarberName'],
      segment: json['segment'] ?? 'STANDARD',
      loyaltyTier: json['loyaltyTier'] ?? 'STANDARD',
      loyaltyPoints: json['loyaltyPoints'] ?? 0,
      lastVisitAt: json['lastVisitAt'] != null ? DateTime.tryParse(json['lastVisitAt']) : null,
    );
  }
}

class CustomerProfile {
  final String id;
  final String fullName;
  final String phone;
  final String? preferredPayment;
  final int totalVisits;

  CustomerProfile({
    required this.id,
    required this.fullName,
    required this.phone,
    this.preferredPayment,
    this.totalVisits = 0,
  });

  factory CustomerProfile.fromJson(Map<String, dynamic> json) {
    return CustomerProfile(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName'] ?? '',
      phone: json['phone'] ?? '',
      preferredPayment: json['preferredPayment'],
      totalVisits: json['totalVisits'] ?? 0,
    );
  }
}

class ErpUserSummary {
  final String id;
  final String email;
  final String displayName;
  final String role;
  final String? roleId;
  final String? roleName;
  final String? branchId;
  final String? branchName;
  final String? barberId;
  final bool active;

  ErpUserSummary({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.roleId,
    this.roleName,
    this.branchId,
    this.branchName,
    this.barberId,
    required this.active,
  });

  factory ErpUserSummary.fromJson(Map<String, dynamic> json) {
    return ErpUserSummary(
      id: json['id']?.toString() ?? '',
      email: json['email'] ?? '',
      displayName: json['displayName'] ?? '',
      role: json['role'] ?? '',
      roleId: json['roleId']?.toString(),
      roleName: json['roleName'],
      branchId: json['branchId']?.toString(),
      branchName: json['branchName'],
      barberId: json['barberId']?.toString(),
      active: json['active'] ?? true,
    );
  }
}

class ErpRoleSummary {
  final String id;
  final String code;
  final String name;
  final String description;
  final bool system;
  final Set<String> permissions;

  ErpRoleSummary({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.system,
    required this.permissions,
  });

  factory ErpRoleSummary.fromJson(Map<String, dynamic> json) {
    return ErpRoleSummary(
      id: json['id']?.toString() ?? '',
      code: json['code'] ?? '',
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      system: json['system'] ?? false,
      permissions: (json['permissions'] as List<dynamic>? ?? [])
          .map((p) => p.toString())
          .toSet(),
    );
  }
}

class AuditLogEntry {
  final String id;
  final String userEmail;
  final String action;
  final String entityName;
  final String? entityId;
  final String? oldValues;
  final String? newValues;
  final DateTime? createdAt;

  AuditLogEntry({
    required this.id,
    required this.userEmail,
    required this.action,
    required this.entityName,
    this.entityId,
    this.oldValues,
    this.newValues,
    this.createdAt,
  });

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) {
    return AuditLogEntry(
      id: json['id']?.toString() ?? '',
      userEmail: json['userEmail'] ?? '',
      action: json['action'] ?? '',
      entityName: json['entityName'] ?? '',
      entityId: json['entityId']?.toString(),
      oldValues: json['oldValues'],
      newValues: json['newValues'],
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt']) : null,
    );
  }
}

class CrmSegment {
  final String name;
  final int customerCount;
  final double averageLifetimeValueEtb;

  CrmSegment({
    required this.name,
    required this.customerCount,
    required this.averageLifetimeValueEtb,
  });

  factory CrmSegment.fromJson(Map<String, dynamic> json) => CrmSegment(
        name: json['name'] ?? json['segment'] ?? '',
        customerCount: json['customerCount'] ?? json['count'] ?? 0,
        averageLifetimeValueEtb: numToDouble(json['averageLifetimeValueEtb'] ?? json['averageSpendEtb']),
      );
}

class SaasSubscription {
  final String planId;
  final String planName;
  final String status;
  final DateTime? renewsAt;

  SaasSubscription({
    required this.planId,
    required this.planName,
    required this.status,
    this.renewsAt,
  });

  factory SaasSubscription.fromJson(Map<String, dynamic> json) => SaasSubscription(
        planId: json['planId']?.toString() ?? '',
        planName: json['planName'] ?? json['currentPlanName'] ?? '',
        status: json['status'] ?? 'ACTIVE',
        renewsAt: json['renewsAt'] != null ? DateTime.tryParse(json['renewsAt']) : null,
      );
}

class SaasUsageReport {
  final int branchCount;
  final int barberCount;
  final int maxBranches;
  final int maxBarbers;

  SaasUsageReport({
    required this.branchCount,
    required this.barberCount,
    required this.maxBranches,
    required this.maxBarbers,
  });

  factory SaasUsageReport.fromJson(Map<String, dynamic> json) => SaasUsageReport(
        branchCount: json['branchCount'] ?? json['branchesUsed'] ?? 0,
        barberCount: json['barberCount'] ?? json['barbersUsed'] ?? 0,
        maxBranches: json['maxBranches'] ?? 0,
        maxBarbers: json['maxBarbers'] ?? 0,
      );
}

class PaymentTransactionSummary {
  final String id;
  final String txRef;
  final String provider;
  final double amountEtb;
  final String status;
  final String? appointmentId;
  final DateTime? createdAt;

  PaymentTransactionSummary({
    required this.id,
    required this.txRef,
    required this.provider,
    required this.amountEtb,
    required this.status,
    this.appointmentId,
    this.createdAt,
  });

  factory PaymentTransactionSummary.fromJson(Map<String, dynamic> json) => PaymentTransactionSummary(
        id: json['id']?.toString() ?? '',
        txRef: json['txRef'] ?? '',
        provider: json['provider'] ?? '',
        amountEtb: numToDouble(json['amountEtb']),
        status: json['status'] ?? '',
        appointmentId: json['appointmentId']?.toString(),
        createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt']) : null,
      );

  bool get canRefund => status == 'SUCCESS';
}

class SaasInvoice {
  final String id;
  final double amountEtb;
  final String status;
  final DateTime? issuedAt;

  SaasInvoice({
    required this.id,
    required this.amountEtb,
    required this.status,
    this.issuedAt,
  });

  factory SaasInvoice.fromJson(Map<String, dynamic> json) => SaasInvoice(
        id: json['id']?.toString() ?? '',
        amountEtb: numToDouble(json['amountEtb']),
        status: json['status'] ?? '',
        issuedAt: json['issuedAt'] != null ? DateTime.tryParse(json['issuedAt']) : null,
      );
}

class UserAuthSession {
  final String id;
  final String deviceInfo;
  final DateTime? lastActiveAt;
  final bool current;

  UserAuthSession({
    required this.id,
    required this.deviceInfo,
    this.lastActiveAt,
    this.current = false,
  });

  factory UserAuthSession.fromJson(Map<String, dynamic> json) => UserAuthSession(
        id: json['id']?.toString() ?? json['sessionId']?.toString() ?? '',
        deviceInfo: json['deviceInfo'] ?? json['userAgent'] ?? 'Unknown device',
        lastActiveAt: json['lastActiveAt'] != null ? DateTime.tryParse(json['lastActiveAt']) : null,
        current: json['current'] == true,
      );
}

class PlatformTenant {
  final String organizationId;
  final String name;
  final String planName;
  final String status;

  PlatformTenant({
    required this.organizationId,
    required this.name,
    required this.planName,
    required this.status,
  });

  factory PlatformTenant.fromJson(Map<String, dynamic> json) => PlatformTenant(
        organizationId: json['organizationId']?.toString() ?? json['id']?.toString() ?? '',
        name: json['name'] ?? json['organizationName'] ?? '',
        planName: json['planName'] ?? '',
        status: json['status'] ?? json['subscriptionStatus'] ?? '',
      );
}

class PlatformTenantDetail {
  final String organizationId;
  final String name;
  final String planName;
  final String? planId;
  final String status;
  final int branchCount;
  final int barberCount;
  final int staffCount;

  PlatformTenantDetail({
    required this.organizationId,
    required this.name,
    required this.planName,
    this.planId,
    required this.status,
    required this.branchCount,
    required this.barberCount,
    this.staffCount = 0,
  });

  factory PlatformTenantDetail.fromJson(Map<String, dynamic> json) {
    final summary = json['summary'] is Map<String, dynamic>
        ? json['summary'] as Map<String, dynamic>
        : json;
    return PlatformTenantDetail(
      organizationId: summary['organizationId']?.toString() ?? summary['id']?.toString() ?? '',
      name: summary['name'] ?? summary['organizationName'] ?? '',
      planName: summary['planName'] ?? '',
      planId: summary['planId']?.toString(),
      status: summary['status'] ?? summary['subscriptionStatus'] ?? '',
      branchCount: (summary['branchCount'] as num?)?.toInt() ??
          (summary['activeBranches'] as num?)?.toInt() ??
          0,
      barberCount: (summary['barberCount'] as num?)?.toInt() ??
          (summary['activeBarbers'] as num?)?.toInt() ??
          0,
      staffCount: (json['staffCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class PlatformAuditEntry {
  final String id;
  final String userEmail;
  final String action;
  final String entityName;
  final String? entityId;
  final String? oldValues;
  final String? newValues;
  final String? createdAt;

  PlatformAuditEntry({
    required this.id,
    required this.userEmail,
    required this.action,
    required this.entityName,
    this.entityId,
    this.oldValues,
    this.newValues,
    this.createdAt,
  });

  factory PlatformAuditEntry.fromJson(Map<String, dynamic> json) => PlatformAuditEntry(
        id: json['id']?.toString() ?? '',
        userEmail: json['userEmail'] ?? '',
        action: json['action'] ?? '',
        entityName: json['entityName'] ?? '',
        entityId: json['entityId']?.toString(),
        oldValues: json['oldValues']?.toString(),
        newValues: json['newValues']?.toString(),
        createdAt: json['createdAt']?.toString(),
      );
}

class MarketingRuleDto {
  final String id;
  final String name;
  final String ruleType;
  final String targetSegment;
  final String channel;
  final String messageTemplate;
  final int daysThreshold;
  final bool active;

  MarketingRuleDto({
    required this.id,
    required this.name,
    required this.ruleType,
    required this.targetSegment,
    required this.channel,
    required this.messageTemplate,
    required this.daysThreshold,
    required this.active,
  });

  factory MarketingRuleDto.fromJson(Map<String, dynamic> json) => MarketingRuleDto(
        id: json['id']?.toString() ?? '',
        name: json['name'] ?? '',
        ruleType: json['ruleType'] ?? 'REBOOKING_REMINDER',
        targetSegment: json['targetSegment'] ?? 'INACTIVE',
        channel: json['channel'] ?? 'SMS',
        messageTemplate: json['messageTemplate'] ?? '',
        daysThreshold: (json['daysThreshold'] as num?)?.toInt() ?? 21,
        active: json['active'] ?? true,
      );
}

class PricingRuleDto {
  final String id;
  final String name;
  final String ruleType;
  final double amountEtb;
  final String amountType;
  final double? minBarberRating;
  final bool appliesWeekend;
  final int? hourStart;
  final int? hourEnd;
  final bool active;
  final int priority;

  PricingRuleDto({
    required this.id,
    required this.name,
    required this.ruleType,
    required this.amountEtb,
    required this.amountType,
    this.minBarberRating,
    required this.appliesWeekend,
    this.hourStart,
    this.hourEnd,
    required this.active,
    required this.priority,
  });

  factory PricingRuleDto.fromJson(Map<String, dynamic> json) => PricingRuleDto(
        id: json['id']?.toString() ?? '',
        name: json['name'] ?? '',
        ruleType: json['ruleType'] ?? 'PROMO',
        amountEtb: numToDouble(json['amountEtb']),
        amountType: json['amountType'] ?? 'FIXED',
        minBarberRating: json['minBarberRating'] != null ? numToDouble(json['minBarberRating']) : null,
        appliesWeekend: json['appliesWeekend'] ?? false,
        hourStart: (json['hourStart'] as num?)?.toInt(),
        hourEnd: (json['hourEnd'] as num?)?.toInt(),
        active: json['active'] ?? true,
        priority: (json['priority'] as num?)?.toInt() ?? 0,
      );

  String get amountLabel =>
      amountType == 'PERCENT' ? '${amountEtb.toStringAsFixed(0)}%' : '${amountEtb.toStringAsFixed(0)} ETB';
}

class DemandHeatCell {
  final int dayOfWeek;
  final String dayLabel;
  final int hour;
  final int bookings;
  final double intensity;

  DemandHeatCell({
    required this.dayOfWeek,
    required this.dayLabel,
    required this.hour,
    required this.bookings,
    required this.intensity,
  });

  factory DemandHeatCell.fromJson(Map<String, dynamic> json) => DemandHeatCell(
        dayOfWeek: (json['dayOfWeek'] as num?)?.toInt() ?? 0,
        dayLabel: json['dayLabel'] ?? '',
        hour: (json['hour'] as num?)?.toInt() ?? 0,
        bookings: (json['bookings'] as num?)?.toInt() ?? 0,
        intensity: numToDouble(json['intensity']),
      );
}

class DemandPeakWindow {
  final int dayOfWeek;
  final String dayLabel;
  final int hour;
  final int bookings;
  final String recommendation;

  DemandPeakWindow({
    required this.dayOfWeek,
    required this.dayLabel,
    required this.hour,
    required this.bookings,
    required this.recommendation,
  });

  factory DemandPeakWindow.fromJson(Map<String, dynamic> json) => DemandPeakWindow(
        dayOfWeek: (json['dayOfWeek'] as num?)?.toInt() ?? 0,
        dayLabel: json['dayLabel'] ?? '',
        hour: (json['hour'] as num?)?.toInt() ?? 0,
        bookings: (json['bookings'] as num?)?.toInt() ?? 0,
        recommendation: json['recommendation'] ?? '',
      );
}

class DemandForecastDto {
  final String organizationId;
  final int totalBookings;
  final List<DemandHeatCell> heatmap;
  final List<DemandPeakWindow> peakWindows;
  final List<DemandPeakWindow> quietWindows;

  DemandForecastDto({
    required this.organizationId,
    required this.totalBookings,
    required this.heatmap,
    required this.peakWindows,
    required this.quietWindows,
  });

  factory DemandForecastDto.fromJson(Map<String, dynamic> json) => DemandForecastDto(
        organizationId: json['organizationId']?.toString() ?? '',
        totalBookings: (json['totalBookings'] as num?)?.toInt() ?? 0,
        heatmap: (json['heatmap'] as List<dynamic>? ?? [])
            .map((e) => DemandHeatCell.fromJson(e as Map<String, dynamic>))
            .toList(),
        peakWindows: (json['peakWindows'] as List<dynamic>? ?? [])
            .map((e) => DemandPeakWindow.fromJson(e as Map<String, dynamic>))
            .toList(),
        quietWindows: (json['quietWindows'] as List<dynamic>? ?? [])
            .map((e) => DemandPeakWindow.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

