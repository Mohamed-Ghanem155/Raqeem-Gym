import 'package:equatable/equatable.dart';
import '../../domain/entities/member.dart';

abstract class MembersState extends Equatable {
  const MembersState();

  @override
  List<Object> get props => [];
}

class MembersInitial extends MembersState {}

class MembersLoading extends MembersState {
  /// آخر قائمة أعضاء محمّلة (لإبقاء الجدول ظاهراً أثناء إعادة التحميل).
  final List<Member> members;

  const MembersLoading({this.members = const []});

  @override
  List<Object> get props => [members];
}

class MembersLoaded extends MembersState {
  final List<Member> members;

  const MembersLoaded({required this.members});

  @override
  List<Object> get props => [members];
}

class MembersError extends MembersState {
  final String message;

  const MembersError({required this.message});

  @override
  List<Object> get props => [message];
}

/// نجاح عملية (إضافة/تعديل/حذف) — يُعرض كإشعار دون استبدال الجدول.
class MembersActionSuccess extends MembersState {
  final String message;

  /// آخر قائمة أعضاء محمّلة (لإبقاء الجدول ظاهراً أثناء إعادة التحميل).
  final List<Member> members;

  const MembersActionSuccess({required this.message, this.members = const []});

  @override
  List<Object> get props => [message, members];
}

/// فشل عملية (إضافة/تعديل/حذف) — يُعرض كإشعار دون استبدال الجدول.
class MembersActionError extends MembersState {
  final String message;

  /// آخر قائمة أعضاء محمّلة (لإبقاء الجدول ظاهراً أثناء إعادة التحميل).
  final List<Member> members;

  const MembersActionError({required this.message, this.members = const []});

  @override
  List<Object> get props => [message, members];
}
