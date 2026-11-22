import 'package:equatable/equatable.dart';
import '../../domain/entities/report_summary.dart';

abstract class ReportsState extends Equatable {
  const ReportsState();

  @override
  List<Object> get props => [];
}

class ReportsInitial extends ReportsState {}

class ReportsLoading extends ReportsState {}

class ReportsLoaded extends ReportsState {
  final ReportSummary summary;
  final String startDate;
  final String endDate;

  const ReportsLoaded({
    required this.summary,
    required this.startDate,
    required this.endDate,
  });

  @override
  List<Object> get props => [summary, startDate, endDate];
}

class ReportsError extends ReportsState {
  final String message;

  const ReportsError({required this.message});

  @override
  List<Object> get props => [message];
}
