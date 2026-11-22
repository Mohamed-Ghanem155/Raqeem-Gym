import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/error/failures.dart';
import '../../domain/entities/report_summary.dart';
import '../../domain/repositories/reports_repository.dart';
import '../datasources/reports_local_data_source.dart';

class ReportsRepositoryImpl implements ReportsRepository {
  final ReportsLocalDataSource localDataSource;

  ReportsRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, ReportSummary>> getReportsSummary(String startDate, String endDate) async {
    try {
      final model = await localDataSource.getReportsSummary(startDate, endDate);
      return Right(model.toEntity());
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }
}
