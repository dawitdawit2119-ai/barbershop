import '../rbac/app_role.dart';
import '../rbac/access_policy.dart';

class AuthSession {
  final String token;
  final String? refreshToken;
  final String userId;
  final String email;
  final String role;
  final String? organizationId;
  final String? branchId;
  final String? customerId;
  final String? barberId;
  final List<String> permissions;

  AuthSession({
    required this.token,
    this.refreshToken,
    required this.userId,
    required this.email,
    required this.role,
    this.organizationId,
    this.branchId,
    this.customerId,
    this.barberId,
    this.permissions = const [],
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      token: json['token'] ?? '',
      refreshToken: json['refreshToken'],
      userId: json['userId']?.toString() ?? '',
      email: json['email'] ?? '',
      role: json['role'] ?? '',
      organizationId: json['organizationId']?.toString(),
      branchId: json['branchId']?.toString(),
      customerId: json['customerId']?.toString(),
      barberId: json['barberId']?.toString(),
      permissions: (json['permissions'] as List<dynamic>?)
              ?.map((p) => p.toString())
              .toList() ??
          const [],
    );
  }

  AuthSession copyWith({
    String? token,
    String? refreshToken,
    String? userId,
    String? email,
    String? role,
    String? organizationId,
    String? branchId,
    String? customerId,
    String? barberId,
    List<String>? permissions,
  }) {
    return AuthSession(
      token: token ?? this.token,
      refreshToken: refreshToken ?? this.refreshToken,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      role: role ?? this.role,
      organizationId: organizationId ?? this.organizationId,
      branchId: branchId ?? this.branchId,
      customerId: customerId ?? this.customerId,
      barberId: barberId ?? this.barberId,
      permissions: permissions ?? this.permissions,
    );
  }

  AppRole get appRole => AppRole.parse(role);

  AccessPolicy get access => AccessPolicy(this);

  bool hasPermission(String code) => permissions.contains(code);

  bool get isStaff => appRole.isStaffOps;

  bool get isBarber => appRole == AppRole.barber;

  bool get isCustomer => appRole == AppRole.customer;

  bool get isSuperAdmin => appRole == AppRole.superAdmin;

  /// True when the role is not one the mobile app knows how to host.
  bool get isUnsupportedRole => !appRole.isSupported;

  /// @Deprecated — use [appRole.shell]. Kept for call sites during migration.
  List<int> get allowedTabIndexes {
    switch (appRole.shell) {
      case AppShellKind.customer:
        return const [0];
      case AppShellKind.barber:
        return const [1];
      case AppShellKind.ops:
        return const [2];
      case AppShellKind.platform:
      case AppShellKind.none:
        return const [];
    }
  }

  int get defaultTabIndex => allowedTabIndexes.isEmpty ? 0 : allowedTabIndexes.first;
}
