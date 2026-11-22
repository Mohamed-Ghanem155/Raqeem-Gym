import '../../domain/entities/bi_dashboard_data.dart';

abstract class BiState {
  const BiState();
}

class BiInitial extends BiState {}

class BiLoading extends BiState {}

class BiLoaded extends BiState {
  final BiDashboardData data;

  const BiLoaded({required this.data});
}

class BiError extends BiState {
  final String message;

  const BiError({required this.message});
}
