import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/attendance_repository.dart';

class RegisterAttendance implements UseCase<String, String> {
  final AttendanceRepository repository;

  RegisterAttendance(this.repository);

  @override
  Future<Either<Failure, String>> call(String identifier,
      {bool force = false, bool allowInactive = false}) async {
    return await repository.registerAttendance(
      identifier,
      force: force,
      allowInactive: allowInactive,
    );
  }
}
