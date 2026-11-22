import 'package:flutter/foundation.dart';
import '../../../../core/models/app_user.dart';
import '../../../../core/services/auth_service.dart';

abstract class AuthLocalDataSource {
  AppUser? get currentUser;
  ValueListenable<AppUser?> get currentUserNotifier;
  String? get lastLoginError;

  Future<AppUser> loginWithPin(String pin);
  Future<AppUser> loginWithPassword(String username, String password);
  Future<void> logout();
  Future<bool> hasDefaultPassword(int userId);
  Future<void> changePassword(int userId, String newPassword);
}

class AuthLocalDataSourceImpl implements AuthLocalDataSource {
  final AuthService authService;

  AuthLocalDataSourceImpl({required this.authService});

  @override
  AppUser? get currentUser => authService.currentUser;

  @override
  ValueListenable<AppUser?> get currentUserNotifier => authService.currentUserNotifier;

  @override
  String? get lastLoginError => authService.lastLoginError;

  @override
  Future<AppUser> loginWithPin(String pin) async {
    final success = await authService.loginWithPin(pin);
    if (!success || authService.currentUser == null) {
      throw Exception(authService.lastLoginError ?? 'رمز PIN غير صحيح');
    }
    return authService.currentUser!;
  }

  @override
  Future<AppUser> loginWithPassword(String username, String password) async {
    final success = await authService.login(username: username, password: password);
    if (!success || authService.currentUser == null) {
      throw Exception(authService.lastLoginError ?? 'اسم المستخدم أو كلمة المرور غير صحيحة');
    }
    return authService.currentUser!;
  }

  @override
  Future<void> logout() async {
    authService.logout();
  }

  @override
  Future<bool> hasDefaultPassword(int userId) {
    return authService.hasDefaultPassword(userId);
  }

  @override
  Future<void> changePassword(int userId, String newPassword) {
    return authService.changeOwnPassword(userId, newPassword);
  }
}
