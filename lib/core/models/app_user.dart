import 'package:equatable/equatable.dart';

enum UserRole {
  admin,
  receptionist,
  trainer,
}

class AppUser extends Equatable {
  final int? id;
  final String username;
  final String displayName;
  final UserRole role;
  final String? pin;
  final String? phone;
  final bool isActive;
  final bool mustChangePassword;
  final String createdAt;
  final String? lastLoginAt;

  const AppUser({
    this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.pin,
    this.phone,
    this.isActive = true,
    this.mustChangePassword = false,
    required this.createdAt,
    this.lastLoginAt,
  });

  bool get isAdmin => role == UserRole.admin;
  bool get isReceptionist => role == UserRole.receptionist;
  bool get isTrainer => role == UserRole.trainer;

  String get roleText {
    switch (role) {
      case UserRole.admin:
        return 'مدير النظام (المالك)';
      case UserRole.receptionist:
        return 'موظف الاستقبال (كاشير)';
      case UserRole.trainer:
        return 'كابتن / مدرب';
    }
  }

  // Permission Checks
  bool get canAccessBi => isAdmin;
  bool get canAccessReports => isAdmin;
  bool get canAccessSettings => isAdmin;
  bool get canDeletePayments => isAdmin;
  bool get canManageUsers => isAdmin;
  bool get canDeleteMembers => isAdmin;

  factory AppUser.fromMap(Map<String, dynamic> map) {
    UserRole parsedRole;
    final r = (map['role'] as String? ?? 'receptionist').toLowerCase();
    if (r == 'admin') {
      parsedRole = UserRole.admin;
    } else if (r == 'trainer') {
      parsedRole = UserRole.trainer;
    } else {
      parsedRole = UserRole.receptionist;
    }

    return AppUser(
      id: map['id'] as int?,
      username: map['username'] as String,
      displayName: map['displayName'] as String,
      role: parsedRole,
      pin: map['pin'] as String?,
      phone: map['phone'] as String?,
      isActive: (map['isActive'] as int? ?? 1) == 1,
      mustChangePassword: (map['mustChangePassword'] as int? ?? 0) == 1,
      createdAt: map['createdAt'] as String? ?? '',
      lastLoginAt: map['lastLoginAt'] as String?,
    );
  }

  Map<String, dynamic> toMap({String? passwordHash, String? salt}) {
    final map = <String, dynamic>{
      'username': username.toLowerCase().trim(),
      'displayName': displayName.trim(),
      'role': role.name,
      'pin': pin?.trim(),
      'phone': phone?.trim(),
      'isActive': isActive ? 1 : 0,
      'mustChangePassword': mustChangePassword ? 1 : 0,
      'createdAt': createdAt,
      'lastLoginAt': lastLoginAt,
    };
    if (id != null) {
      map['id'] = id;
    }
    if (passwordHash != null) {
      map['passwordHash'] = passwordHash;
    }
    if (salt != null) {
      map['salt'] = salt;
    }
    return map;
  }

  AppUser copyWith({
    int? id,
    String? username,
    String? displayName,
    UserRole? role,
    String? pin,
    String? phone,
    bool? isActive,
    bool? mustChangePassword,
    String? createdAt,
    String? lastLoginAt,
  }) {
    return AppUser(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      pin: pin ?? this.pin,
      phone: phone ?? this.phone,
      isActive: isActive ?? this.isActive,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      createdAt: createdAt ?? this.createdAt,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
    );
  }

  @override
  List<Object?> get props => [
        id,
        username,
        displayName,
        role,
        pin,
        phone,
        isActive,
        mustChangePassword,
        createdAt,
        lastLoginAt,
      ];
}
