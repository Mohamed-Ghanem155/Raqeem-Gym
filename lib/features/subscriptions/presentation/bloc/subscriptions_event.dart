import 'package:equatable/equatable.dart';

abstract class SubscriptionsEvent extends Equatable {
  const SubscriptionsEvent();

  @override
  List<Object> get props => [];
}

class LoadSubscriptionsEvent extends SubscriptionsEvent {}

class RenewSubscriptionEvent extends SubscriptionsEvent {
  final int memberId;
  final String newType;
  final double price;
  final String newEndDate;
  final String paymentMethod;

  const RenewSubscriptionEvent({
    required this.memberId,
    required this.newType,
    required this.price,
    required this.newEndDate,
    this.paymentMethod = 'نقدي',
  });

  @override
  List<Object> get props => [memberId, newType, price, newEndDate, paymentMethod];
}

class FreezeSubscriptionEvent extends SubscriptionsEvent {
  final int memberId;
  final int freezeDays;
  final String reason;

  const FreezeSubscriptionEvent({
    required this.memberId,
    required this.freezeDays,
    required this.reason,
  });

  @override
  List<Object> get props => [memberId, freezeDays, reason];
}

class UnfreezeSubscriptionEvent extends SubscriptionsEvent {
  final int memberId;

  const UnfreezeSubscriptionEvent({required this.memberId});

  @override
  List<Object> get props => [memberId];
}
