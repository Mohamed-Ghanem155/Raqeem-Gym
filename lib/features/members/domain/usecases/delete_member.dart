import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/members_repository.dart';

class DeleteMember implements UseCase<Unit, int> {
  final MembersRepository repository;

  DeleteMember(this.repository);

  @override
  Future<Either<Failure, Unit>> call(int params) async {
    return await repository.deleteMember(params);
  }
}
