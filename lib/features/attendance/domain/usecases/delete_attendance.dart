import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/attendance_repository.dart';

class DeleteAttendance implements UseCase<Unit, int> {
  final AttendanceRepository repository;

  DeleteAttendance(this.repository);

  @override
  Future<Either<Failure, Unit>> call(int id) async {
    return await repository.deleteAttendance(id);
  }
}
