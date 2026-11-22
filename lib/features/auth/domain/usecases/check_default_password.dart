import '../repositories/auth_repository.dart';

class CheckDefaultPasswordUseCase {
  final AuthRepository repository;
  const CheckDefaultPasswordUseCase(this.repository);

  Future<bool> call(int userId) {
    return repository.hasDefaultPassword(userId);
  }
}
