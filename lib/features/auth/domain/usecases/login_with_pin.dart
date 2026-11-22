import '../../../../core/models/app_user.dart';
import '../repositories/auth_repository.dart';

class LoginWithPinUseCase {
  final AuthRepository repository;
  const LoginWithPinUseCase(this.repository);

  Future<AppUser> call(String pin) {
    return repository.loginWithPin(pin);
  }
}
