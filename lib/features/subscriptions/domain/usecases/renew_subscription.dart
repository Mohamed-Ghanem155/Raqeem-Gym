import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/subscriptions_repository.dart';
import 'package:equatable/equatable.dart';

class RenewSubscriptionParams extends Equatable {
  final int memberId;
  final String newType;
  final double price;
  final String newEndDate;
  final String paymentMethod;

  const RenewSubscriptionParams({
    required this.memberId,
    required this.newType,
    required this.price,
    required this.newEndDate,
    this.paymentMethod = 'نقدي',
  });

  @override
  List<Object?> get props => [memberId, newType, price, newEndDate, paymentMethod];
}

class RenewSubscription implements UseCase<Unit, RenewSubscriptionParams> {
  final SubscriptionsRepository repository;

  RenewSubscription(this.repository);

  @override
  Future<Either<Failure, Unit>> call(RenewSubscriptionParams params) async {
    return await repository.renewSubscription(params.memberId, params.newType, params.price, params.newEndDate, paymentMethod: params.paymentMethod);
  }
}
