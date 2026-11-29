import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/error/failures.dart';
import '../../domain/entities/attendance_record.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../datasources/attendance_local_data_source.dart';

class AttendanceRepositoryImpl implements AttendanceRepository {
  final AttendanceLocalDataSource localDataSource;

  AttendanceRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<AttendanceRecord>>> getTodayAttendance() async {
    try {
      final models = await localDataSource.getTodayAttendance();
      return Right(models.map((model) => model.toEntity()).toList());
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, String>> registerAttendance(String identifier,
      {bool force = false, bool allowInactive = false}) async {
    try {
      final message = await localDataSource.registerAttendance(
        identifier,
        force: force,
        allowInactive: allowInactive,
      );
      return Right(message);
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteAttendance(int id) async {
    try {
      await localDataSource.deleteAttendance(id);
      return const Right(unit);
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }
}
