import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/member.dart';

abstract class MembersRepository {
  Future<Either<Failure, List<Member>>> getMembers();
  Future<Either<Failure, Member>> addMember(Member member);
  Future<Either<Failure, Unit>> deleteMember(int id);
  Future<Either<Failure, Unit>> updateMember(Member member);
  Future<Either<Failure, List<Member>>> searchMembers(String query, String filter);
}
