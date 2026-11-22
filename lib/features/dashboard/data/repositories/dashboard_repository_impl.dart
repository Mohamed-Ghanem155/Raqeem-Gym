import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/error/failures.dart';
import '../../domain/entities/dashboard_stats.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../datasources/dashboard_local_data_source.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardLocalDataSource localDataSource;

  DashboardRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, DashboardStats>> getDashboardStats() async {
    try {
      final statsModel = await localDataSource.getDashboardStats();
      return Right(statsModel.toEntity());
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }
}
