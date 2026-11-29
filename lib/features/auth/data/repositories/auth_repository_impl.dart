import 'package:flutter/foundation.dart';
import '../../../../core/models/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_local_data_source.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthLocalDataSource localDataSource;

  AuthRepositoryImpl({required this.localDataSource});

  @override
  AppUser? get currentUser => localDataSource.currentUser;

  @override
  ValueListenable<AppUser?> get currentUserNotifier => localDataSource.currentUserNotifier;

  @override
  String? get lastLoginError => localDataSource.lastLoginError;

  @override
  Future<bool> hasAnyUsers() => localDataSource.hasAnyUsers();

  @override
  Future<AppUser> createFirstAdmin({
    required String username,
    required String displayName,
    required String password,
    required String pin,
  }) {
    return localDataSource.createFirstAdmin(
      username: username,
      displayName: displayName,
      password: password,
      pin: pin,
    );
  }

  @override
  Future<AppUser> loginWithPin(String pin) {
    return localDataSource.loginWithPin(pin);
  }

  @override
  Future<AppUser> loginWithPassword(String username, String password) {
    return localDataSource.loginWithPassword(username, password);
  }

  @override
  Future<void> logout() {
    return localDataSource.logout();
  }

  @override
  Future<bool> hasDefaultPassword(int userId) {
    return localDataSource.hasDefaultPassword(userId);
  }

  @override
  Future<void> changePassword(int userId, String newPassword) {
    return localDataSource.changePassword(userId, newPassword);
  }
}
