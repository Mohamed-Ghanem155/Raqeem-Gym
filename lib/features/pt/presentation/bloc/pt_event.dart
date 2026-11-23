import 'package:equatable/equatable.dart';
import '../../domain/entities/trainer.dart';
import '../../domain/entities/pt_subscription.dart';

abstract class PtEvent extends Equatable {
  const PtEvent();

  @override
  List<Object?> get props => [];
}

class LoadPtDataEvent extends PtEvent {}

class AddTrainerEvent extends PtEvent {
  final Trainer trainer;

  const AddTrainerEvent(this.trainer);

  @override
  List<Object?> get props => [trainer];
}

class UpdateTrainerEvent extends PtEvent {
  final Trainer trainer;

  const UpdateTrainerEvent(this.trainer);

  @override
  List<Object?> get props => [trainer];
}

class DeleteTrainerEvent extends PtEvent {
  final int trainerId;

  const DeleteTrainerEvent(this.trainerId);

  @override
  List<Object?> get props => [trainerId];
}

class AddPtSubscriptionEvent extends PtEvent {
  final PtSubscription subscription;

  const AddPtSubscriptionEvent(this.subscription);

  @override
  List<Object?> get props => [subscription];
}

class DeductPtSessionEvent extends PtEvent {
  final int ptSubscriptionId;
  final String notes;

  const DeductPtSessionEvent({required this.ptSubscriptionId, this.notes = ''});

  @override
  List<Object?> get props => [ptSubscriptionId, notes];
}
