import 'package:equatable/equatable.dart';

abstract class AttendanceEvent extends Equatable {
  const AttendanceEvent();

  @override
  List<Object> get props => [];
}

class LoadTodayAttendanceEvent extends AttendanceEvent {}

class RegisterAttendanceEvent extends AttendanceEvent {
  final String identifier;
  final bool force;

  const RegisterAttendanceEvent({required this.identifier, this.force = false});

  @override
  List<Object> get props => [identifier];
}

class DeleteAttendanceEvent extends AttendanceEvent {
  final int id;

  const DeleteAttendanceEvent({required this.id});

  @override
  List<Object> get props => [id];
}
