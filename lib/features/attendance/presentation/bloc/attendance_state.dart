import 'package:equatable/equatable.dart';
import '../../domain/entities/attendance_record.dart';

abstract class AttendanceState extends Equatable {
  const AttendanceState();

  @override
  List<Object> get props => [];
}

class AttendanceInitial extends AttendanceState {}

class AttendanceLoading extends AttendanceState {}

class AttendanceLoaded extends AttendanceState {
  final List<AttendanceRecord> records;

  const AttendanceLoaded({required this.records});

  @override
  List<Object> get props => [records];
}

class AttendanceError extends AttendanceState {
  final String message;

  const AttendanceError({required this.message});

  @override
  List<Object> get props => [message];
}

class AttendanceRegisteredSuccess extends AttendanceState {
  final String message;
  final bool isWarning;

  const AttendanceRegisteredSuccess({
    required this.message,
    this.isWarning = false,
  });

  @override
  List<Object> get props => [message, isWarning];
}
