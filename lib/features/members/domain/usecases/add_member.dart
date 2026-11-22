import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/member.dart';
import '../repositories/members_repository.dart';

class AddMember implements UseCase<Member, Member> {
  final MembersRepository repository;

  AddMember(this.repository);

  @override
  Future<Either<Failure, Member>> call(Member params) async {
    return await repository.addMember(params);
  }
}
