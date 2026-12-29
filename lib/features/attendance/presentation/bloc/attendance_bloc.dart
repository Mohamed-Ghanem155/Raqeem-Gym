import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/get_today_attendance.dart';
import '../../domain/usecases/register_attendance.dart';
import '../../domain/usecases/delete_attendance.dart';
import 'attendance_event.dart';
import 'attendance_state.dart';

class AttendanceBloc extends Bloc<AttendanceEvent, AttendanceState> {
  final GetTodayAttendance getTodayAttendance;
  final RegisterAttendance registerAttendance;
  final DeleteAttendance deleteAttendance;

  AttendanceBloc({
    required this.getTodayAttendance,
    required this.registerAttendance,
    required this.deleteAttendance,
  }) : super(AttendanceInitial()) {
    on<LoadTodayAttendanceEvent>(_onLoadTodayAttendance);
    on<RegisterAttendanceEvent>(_onRegisterAttendance);
    on<DeleteAttendanceEvent>(_onDeleteAttendance);
  }

  Future<void> _onLoadTodayAttendance(LoadTodayAttendanceEvent event, Emitter<AttendanceState> emit) async {
    emit(AttendanceLoading());
    final failureOrRecords = await getTodayAttendance(const NoParams());
    emit(failureOrRecords.fold(
      (failure) => AttendanceError(message: failure.message),
      (records) => AttendanceLoaded(records: records),
    ));
  }

  Future<void> _onRegisterAttendance(RegisterAttendanceEvent event, Emitter<AttendanceState> emit) async {
    final currentState = state;
    emit(AttendanceLoading());
    final failureOrMsg = await registerAttendance(
      event.identifier,
      force: event.force,
      allowInactive: event.allowInactive,
    );
    
    failureOrMsg.fold(
      (failure) {
        emit(AttendanceError(message: failure.message));
        if (currentState is AttendanceLoaded) {
          emit(currentState);
        } else {
          add(LoadTodayAttendanceEvent());
        }
      },
      (msg) {
        emit(AttendanceRegisteredSuccess(
          message: msg,
          isWarning: msg.startsWith('⚠️') || msg.startsWith('❄️') || msg.startsWith('💡'),
        ));
        add(LoadTodayAttendanceEvent());
      },
    );
  }

  Future<void> _onDeleteAttendance(DeleteAttendanceEvent event, Emitter<AttendanceState> emit) async {
    final currentState = state;
    emit(AttendanceLoading());
    final failureOrUnit = await deleteAttendance(event.id);
    failureOrUnit.fold(
      (failure) {
        emit(AttendanceError(message: failure.message));
        // فشل الحذف لا يمسح قائمة اليوم من الشاشة؛ نرجعها كما كانت
        // (أو نعيد تحميلها لو لم تكن محمّلة أصلاً).
        if (currentState is AttendanceLoaded) {
          emit(currentState);
        } else {
          add(LoadTodayAttendanceEvent());
        }
      },
      (_) => add(LoadTodayAttendanceEvent()),
    );
  }
}
