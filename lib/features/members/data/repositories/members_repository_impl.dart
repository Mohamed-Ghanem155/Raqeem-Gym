import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/member.dart';
import '../../domain/repositories/members_repository.dart';
import '../datasources/members_local_data_source.dart';
import '../models/member_model.dart';

class MembersRepositoryImpl implements MembersRepository {
  final MembersLocalDataSource localDataSource;

  MembersRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<Member>>> getMembers() async {
    try {
      final memberModels = await localDataSource.getMembers();
      final members = memberModels.map((model) => model.toEntity()).toList();
      return Right(members);
    } on DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Member>> addMember(Member member) async {
    try {
      final memberModel = MemberModel.fromEntity(member);
      final addedModel = await localDataSource.addMember(memberModel);
      return Right(addedModel.toEntity());
    } on DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteMember(int id) async {
    try {
      await localDataSource.deleteMember(id);
      return const Right(unit);
    } on DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> updateMember(Member member) async {
    try {
      final memberModel = MemberModel.fromEntity(member);
      await localDataSource.updateMember(memberModel);
      return const Right(unit);
    } on DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, List<Member>>> searchMembers(String query, String filter) async {
    try {
      final memberModels = await localDataSource.searchMembers(query, filter);
      final members = memberModels.map((model) => model.toEntity()).toList();
      return Right(members);
    } on DatabaseException {
      return Left(DatabaseFailure());
    }
  }
}
