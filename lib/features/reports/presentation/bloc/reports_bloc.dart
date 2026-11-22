import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/usecases/get_reports_summary.dart';
import 'reports_event.dart';
import 'reports_state.dart';

class ReportsBloc extends Bloc<ReportsEvent, ReportsState> {
  final GetReportsSummary getReportsSummary;

  ReportsBloc({
    required this.getReportsSummary,
  }) : super(ReportsInitial()) {
    on<LoadReportsEvent>(_onLoadReports);
  }

  Future<void> _onLoadReports(LoadReportsEvent event, Emitter<ReportsState> emit) async {
    emit(ReportsLoading());
    
    final params = GetReportsSummaryParams(
      startDate: event.startDate,
      endDate: event.endDate,
    );
    
    final failureOrSummary = await getReportsSummary(params);
    
    emit(failureOrSummary.fold(
      (failure) => ReportsError(message: failure.message),
      (summary) => ReportsLoaded(
        summary: summary,
        startDate: event.startDate,
        endDate: event.endDate,
      ),
    ));
  }
}
