import '../../../../core/models/app_user.dart';
import '../repositories/auth_repository.dart';

class LoginWithPasswordUseCase {
  final AuthRepository repository;
  const LoginWithPasswordUseCase(this.repository);

  Future<AppUser> call(String username, String password) {
    return repository.loginWithPassword(username, password);
  }
}
