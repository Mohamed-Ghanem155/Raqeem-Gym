import '../../../../core/models/app_user.dart';

class UserModel extends AppUser {
  const UserModel({
    super.id,
    required super.username,
    required super.displayName,
    required super.role,
    super.pin,
    super.phone,
    super.isActive,
    super.mustChangePassword,
    required super.createdAt,
    super.lastLoginAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    final u = AppUser.fromMap(map);
    return UserModel(
      id: u.id,
      username: u.username,
      displayName: u.displayName,
      role: u.role,
      pin: u.pin,
      phone: u.phone,
      isActive: u.isActive,
      mustChangePassword: u.mustChangePassword,
      createdAt: u.createdAt,
      lastLoginAt: u.lastLoginAt,
    );
  }

  factory UserModel.fromEntity(AppUser user) {
    return UserModel(
      id: user.id,
      username: user.username,
      displayName: user.displayName,
      role: user.role,
      pin: user.pin,
      phone: user.phone,
      isActive: user.isActive,
      mustChangePassword: user.mustChangePassword,
      createdAt: user.createdAt,
      lastLoginAt: user.lastLoginAt,
    );
  }
}
