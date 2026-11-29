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
  final bool allowInactive;

  const RegisterAttendanceEvent({
    required this.identifier,
    this.force = false,
    this.allowInactive = false,
  });

  @override
  List<Object> get props => [identifier, force, allowInactive];
}

class DeleteAttendanceEvent extends AttendanceEvent {
  final int id;

  const DeleteAttendanceEvent({required this.id});

  @override
  List<Object> get props => [id];
}
