import 'package:equatable/equatable.dart';
import '../../domain/entities/subscription.dart';

abstract class SubscriptionsState extends Equatable {
  const SubscriptionsState();

  @override
  List<Object> get props => [];
}

class SubscriptionsInitial extends SubscriptionsState {}

class SubscriptionsLoading extends SubscriptionsState {}

class SubscriptionsLoaded extends SubscriptionsState {
  final List<Subscription> subscriptions;

  const SubscriptionsLoaded({required this.subscriptions});

  @override
  List<Object> get props => [subscriptions];
}

class SubscriptionsError extends SubscriptionsState {
  final String message;

  const SubscriptionsError({required this.message});

  @override
  List<Object> get props => [message];
}

class SubscriptionRenewedSuccess extends SubscriptionsState {}

class SubscriptionFrozenSuccess extends SubscriptionsState {
  final String message;
  const SubscriptionFrozenSuccess({this.message = 'تم تجميد الاشتراك بنجاح'});

  @override
  List<Object> get props => [message];
}

class SubscriptionUnfrozenSuccess extends SubscriptionsState {
  final String message;
  const SubscriptionUnfrozenSuccess({this.message = 'تم إلغاء تجميد الاشتراك وتفعيله بنجاح'});

  @override
  List<Object> get props => [message];
}
