import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login_with_pin.dart';
import '../../domain/usecases/login_with_password.dart';
import '../../domain/usecases/logout.dart';
import '../../domain/usecases/check_default_password.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final LoginWithPinUseCase loginWithPinUseCase;
  final LoginWithPasswordUseCase loginWithPasswordUseCase;
  final LogoutUseCase logoutUseCase;
  final CheckDefaultPasswordUseCase checkDefaultPasswordUseCase;
  final AuthRepository authRepository;

  AuthBloc({
    required this.loginWithPinUseCase,
    required this.loginWithPasswordUseCase,
    required this.logoutUseCase,
    required this.checkDefaultPasswordUseCase,
    required this.authRepository,
  }) : super(const AuthInitial()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<CreateFirstAdminSubmitted>(_onCreateFirstAdmin);
    on<LoginWithPinSubmitted>(_onLoginWithPin);
    on<LoginWithPasswordSubmitted>(_onLoginWithPassword);
    on<LogoutSubmitted>(_onLogout);
    on<ClearAuthError>((event, emit) {
      if (state is AuthUnauthenticated) {
        emit(const AuthUnauthenticated(errorMessage: null));
      }
    });
  }

  Future<void> _onCheckRequested(AuthCheckRequested event, Emitter<AuthState> emit) async {
    final user = authRepository.currentUser;
    if (user != null) {
      final mustChange = user.id != null ? await checkDefaultPasswordUseCase(user.id!) : false;
      emit(AuthAuthenticated(user: user, mustChangePassword: mustChange));
    } else if (!await authRepository.hasAnyUsers()) {
      emit(const AuthSetupRequired());
    } else {
      emit(const AuthUnauthenticated());
    }
  }

  Future<void> _onCreateFirstAdmin(
      CreateFirstAdminSubmitted event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    try {
      final user = await authRepository.createFirstAdmin(
        username: event.username,
        displayName: event.displayName,
        password: event.password,
        pin: event.pin,
      );
      emit(AuthAuthenticated(user: user, mustChangePassword: false));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(AuthSetupRequired(errorMessage: msg));
    }
  }

  Future<void> _onLoginWithPin(LoginWithPinSubmitted event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    try {
      final user = await loginWithPinUseCase(event.pin);
      final mustChange = user.id != null ? await checkDefaultPasswordUseCase(user.id!) : false;
      emit(AuthAuthenticated(user: user, mustChangePassword: mustChange));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(AuthUnauthenticated(errorMessage: msg));
    }
  }

  Future<void> _onLoginWithPassword(LoginWithPasswordSubmitted event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    try {
      final user = await loginWithPasswordUseCase(event.username, event.password);
      final mustChange = user.id != null ? await checkDefaultPasswordUseCase(user.id!) : false;
      emit(AuthAuthenticated(user: user, mustChangePassword: mustChange));
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      emit(AuthUnauthenticated(errorMessage: msg));
    }
  }

  Future<void> _onLogout(LogoutSubmitted event, Emitter<AuthState> emit) async {
    emit(const AuthLoading());
    await logoutUseCase();
    emit(const AuthUnauthenticated());
  }
}
