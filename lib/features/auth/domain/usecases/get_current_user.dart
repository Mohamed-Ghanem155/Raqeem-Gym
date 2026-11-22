import '../../../../core/models/app_user.dart';
import '../repositories/auth_repository.dart';

class GetCurrentUserUseCase {
  final AuthRepository repository;
  const GetCurrentUserUseCase(this.repository);

  AppUser? call() {
    return repository.currentUser;
  }
}
