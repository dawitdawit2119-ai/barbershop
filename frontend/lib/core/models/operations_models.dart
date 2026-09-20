import 'json_utils.dart';

class ChairDto {
  final String id;
  final String branchId;
  final String label;
  final int sortOrder;
  final bool active;
  final String status;
  final String? assignedBarberId;
  final String? assignedBarberName;
  final String? currentCustomerName;

  ChairDto({
    required this.id,
    required this.branchId,
    required this.label,
    required this.sortOrder,
    required this.active,
    required this.status,
    this.assignedBarberId,
    this.assignedBarberName,
    this.currentCustomerName,
  });

  factory ChairDto.fromJson(Map<String, dynamic> json) {
    return ChairDto(
      id: json['id']?.toString() ?? '',
      branchId: json['branchId']?.toString() ?? '',
      label: json['label'] ?? '',
      sortOrder: json['sortOrder'] ?? 0,
      active: json['active'] == true,
      status: json['status'] ?? 'AVAILABLE',
      assignedBarberId: json['assignedBarberId']?.toString(),
      assignedBarberName: json['assignedBarberName'] as String?,
      currentCustomerName: json['currentCustomerName'] as String?,
    );
  }
}

class BranchUtilization {
  final String branchId;
  final int totalChairs;
  final int activeChairs;
  final int occupiedChairs;
  final double utilizationPercent;
  final List<ChairDto> chairs;

  BranchUtilization({
    required this.branchId,
    required this.totalChairs,
    required this.activeChairs,
    required this.occupiedChairs,
    required this.utilizationPercent,
    required this.chairs,
  });

  factory BranchUtilization.fromJson(Map<String, dynamic> json) {
    return BranchUtilization(
      branchId: json['branchId']?.toString() ?? '',
      totalChairs: json['totalChairs'] ?? 0,
      activeChairs: json['activeChairs'] ?? 0,
      occupiedChairs: json['occupiedChairs'] ?? 0,
      utilizationPercent: numToDouble(json['utilizationPercent']),
      chairs: (json['chairs'] as List<dynamic>? ?? [])
          .map((c) => ChairDto.fromJson(c as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ShiftTemplate {
  final String id;
  final String branchId;
  final String name;
  final String startTime;
  final String endTime;
  final int daysMask;
  final bool active;

  ShiftTemplate({
    required this.id,
    required this.branchId,
    required this.name,
    required this.startTime,
    required this.endTime,
    required this.daysMask,
    required this.active,
  });

  factory ShiftTemplate.fromJson(Map<String, dynamic> json) {
    return ShiftTemplate(
      id: json['id']?.toString() ?? '',
      branchId: json['branchId']?.toString() ?? '',
      name: json['name'] ?? '',
      startTime: json['startTime']?.toString() ?? '',
      endTime: json['endTime']?.toString() ?? '',
      daysMask: json['daysMask'] ?? 0,
      active: json['active'] == true,
    );
  }
}

class CashDrawerStatus {
  final String id;
  final String branchId;
  final String status;
  final double openingBalanceEtb;
  final double cashSalesEtb;
  final double cashInEtb;
  final double cashOutEtb;
  final double cashRefundsEtb;
  final double expectedCashEtb;
  final double? actualCashEtb;
  final double? varianceEtb;
  final String? closeNotes;
  final String? openedByName;
  final String? openedAt;
  final String? closedByName;
  final String? closedAt;

  CashDrawerStatus({
    required this.id,
    required this.branchId,
    required this.status,
    required this.openingBalanceEtb,
    required this.cashSalesEtb,
    required this.cashInEtb,
    required this.cashOutEtb,
    required this.cashRefundsEtb,
    required this.expectedCashEtb,
    this.actualCashEtb,
    this.varianceEtb,
    this.closeNotes,
    this.openedByName,
    this.openedAt,
    this.closedByName,
    this.closedAt,
  });

  bool get isOpen => status.toUpperCase() == 'OPEN';

  factory CashDrawerStatus.fromJson(Map<String, dynamic> json) {
    return CashDrawerStatus(
      id: json['id']?.toString() ?? '',
      branchId: json['branchId']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      openingBalanceEtb: numToDouble(json['openingBalanceEtb']),
      cashSalesEtb: numToDouble(json['cashSalesEtb']),
      cashInEtb: numToDouble(json['cashInEtb']),
      cashOutEtb: numToDouble(json['cashOutEtb']),
      cashRefundsEtb: numToDouble(json['cashRefundsEtb']),
      expectedCashEtb: numToDouble(json['expectedCashEtb']),
      actualCashEtb: json['actualCashEtb'] != null ? numToDouble(json['actualCashEtb']) : null,
      varianceEtb: json['varianceEtb'] != null ? numToDouble(json['varianceEtb']) : null,
      closeNotes: json['closeNotes'] as String?,
      openedByName: json['openedByName'] as String?,
      openedAt: json['openedAt']?.toString(),
      closedByName: json['closedByName'] as String?,
      closedAt: json['closedAt']?.toString(),
    );
  }
}
