import 'package:equatable/equatable.dart';
import '../../domain/entities/trainer.dart';
import '../../domain/entities/pt_subscription.dart';

abstract class PtState extends Equatable {
  const PtState();

  @override
  List<Object?> get props => [];
}

class PtInitial extends PtState {}

class PtLoading extends PtState {}

class PtLoaded extends PtState {
  final List<Trainer> trainers;
  final List<PtSubscription> subscriptions;

  const PtLoaded({
    required this.trainers,
    required this.subscriptions,
  });

  @override
  List<Object?> get props => [trainers, subscriptions];
}

class PtActionSuccess extends PtState {
  final String message;

  const PtActionSuccess(this.message);

  @override
  List<Object?> get props => [message];
}

class PtError extends PtState {
  final String message;

  const PtError(this.message);

  @override
  List<Object?> get props => [message];
}
