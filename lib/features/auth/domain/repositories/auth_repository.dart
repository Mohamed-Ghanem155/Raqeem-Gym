import 'package:flutter/foundation.dart';
import '../../../../core/models/app_user.dart';

abstract class AuthRepository {
  AppUser? get currentUser;
  ValueListenable<AppUser?> get currentUserNotifier;
  String? get lastLoginError;

  Future<bool> hasAnyUsers();
  Future<AppUser> createFirstAdmin({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  });
  Future<AppUser> loginWithPin(String pin);
  Future<AppUser> loginWithPassword(String username, String password);
  Future<void> logout();
  Future<bool> hasDefaultPassword(int userId);
  Future<void> changePassword(int userId, String newPassword);
}
