import 'package:equatable/equatable.dart';
import '../../../../core/models/app_user.dart';

abstract class AuthState extends Equatable {
  const AuthState();

  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {
  const AuthInitial();
}

class AuthLoading extends AuthState {
  const AuthLoading();
}

class AuthAuthenticated extends AuthState {
  final AppUser user;
  final bool mustChangePassword;

  const AuthAuthenticated({
    required this.user,
    this.mustChangePassword = false,
  });

  @override
  List<Object?> get props => [user, mustChangePassword];
}

class AuthUnauthenticated extends AuthState {
  final String? errorMessage;

  const AuthUnauthenticated({this.errorMessage});

  @override
  List<Object?> get props => [errorMessage];
}
