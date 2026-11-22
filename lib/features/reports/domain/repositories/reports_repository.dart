import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/report_summary.dart';

abstract class ReportsRepository {
  Future<Either<Failure, ReportSummary>> getReportsSummary(String startDate, String endDate);
}
