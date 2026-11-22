import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/report_summary.dart';
import '../repositories/reports_repository.dart';
import 'package:equatable/equatable.dart';

class GetReportsSummaryParams extends Equatable {
  final String startDate;
  final String endDate;

  const GetReportsSummaryParams({required this.startDate, required this.endDate});

  @override
  List<Object?> get props => [startDate, endDate];
}

class GetReportsSummary implements UseCase<ReportSummary, GetReportsSummaryParams> {
  final ReportsRepository repository;

  GetReportsSummary(this.repository);

  @override
  Future<Either<Failure, ReportSummary>> call(GetReportsSummaryParams params) async {
    return await repository.getReportsSummary(params.startDate, params.endDate);
  }
}
