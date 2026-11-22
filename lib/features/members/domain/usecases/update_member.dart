import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/member.dart';
import '../repositories/members_repository.dart';

class UpdateMember implements UseCase<Unit, Member> {
  final MembersRepository repository;
  UpdateMember(this.repository);
  @override
  Future<Either<Failure, Unit>> call(Member params) async {
    return await repository.updateMember(params);
  }
}
