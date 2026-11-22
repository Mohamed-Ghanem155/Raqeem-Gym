import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/member.dart';
import '../repositories/members_repository.dart';

class GetMembers implements UseCase<List<Member>, NoParams> {
  final MembersRepository repository;

  GetMembers(this.repository);

  @override
  Future<Either<Failure, List<Member>>> call(NoParams params) async {
    return await repository.getMembers();
  }
}
