import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/member.dart';
import '../repositories/members_repository.dart';

class SearchMembersParams extends Equatable {
  final String query;
  final String filter;
  const SearchMembersParams({required this.query, required this.filter});
  @override
  List<Object?> get props => [query, filter];
}

class SearchMembers implements UseCase<List<Member>, SearchMembersParams> {
  final MembersRepository repository;
  SearchMembers(this.repository);
  @override
  Future<Either<Failure, List<Member>>> call(SearchMembersParams params) async {
    return await repository.searchMembers(params.query, params.filter);
  }
}
