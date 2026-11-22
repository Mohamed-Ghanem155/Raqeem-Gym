import 'package:equatable/equatable.dart';
import '../../domain/entities/member.dart';

abstract class MembersEvent extends Equatable {
  const MembersEvent();

  @override
  List<Object> get props => [];
}

class LoadMembersEvent extends MembersEvent {}

class AddMemberEvent extends MembersEvent {
  final Member member;

  const AddMemberEvent({required this.member});

  @override
  List<Object> get props => [member];
}

class DeleteMemberEvent extends MembersEvent {
  final int id;

  const DeleteMemberEvent({required this.id});

  @override
  List<Object> get props => [id];
}

class UpdateMemberEvent extends MembersEvent {
  final Member member;

  const UpdateMemberEvent({required this.member});

  @override
  List<Object> get props => [member];
}

class SearchMembersEvent extends MembersEvent {
  final String query;
  final String filter;

  const SearchMembersEvent({required this.query, required this.filter});

  @override
  List<Object> get props => [query, filter];
}
