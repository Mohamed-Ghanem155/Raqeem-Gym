import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/usecases/get_bi_dashboard_data.dart';
import 'bi_event.dart';
import 'bi_state.dart';

class BiBloc extends Bloc<BiEvent, BiState> {
  final GetBiDashboardData getBiDashboardData;

  BiBloc({required this.getBiDashboardData}) : super(BiInitial()) {
    on<LoadBiDashboardEvent>(_onLoadBiDashboard);
  }

  Future<void> _onLoadBiDashboard(LoadBiDashboardEvent event, Emitter<BiState> emit) async {
    emit(BiLoading());
    final failureOrData = await getBiDashboardData(const NoParams());
    emit(failureOrData.fold(
      (failure) => BiError(message: failure.message),
      (data) => BiLoaded(data: data),
    ));
  }
}
