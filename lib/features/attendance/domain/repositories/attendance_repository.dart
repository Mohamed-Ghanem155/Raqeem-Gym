import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/attendance_record.dart';

abstract class AttendanceRepository {
  Future<Either<Failure, List<AttendanceRecord>>> getTodayAttendance();
  Future<Either<Failure, String>> registerAttendance(String identifier,
      {bool force = false, bool allowInactive = false});
  Future<Either<Failure, Unit>> deleteAttendance(int id);
}
