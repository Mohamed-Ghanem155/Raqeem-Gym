import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();

  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {
  const AuthCheckRequested();
}

class LoginWithPinSubmitted extends AuthEvent {
  final String pin;

  const LoginWithPinSubmitted(this.pin);

  @override
  List<Object?> get props => [pin];
}

class LoginWithPasswordSubmitted extends AuthEvent {
  final String username;
  final String password;

  const LoginWithPasswordSubmitted({
    required this.username,
    required this.password,
  });

  @override
  List<Object?> get props => [username, password];
}

class LogoutSubmitted extends AuthEvent {
  const LogoutSubmitted();
}

class ClearAuthError extends AuthEvent {
  const ClearAuthError();
}
