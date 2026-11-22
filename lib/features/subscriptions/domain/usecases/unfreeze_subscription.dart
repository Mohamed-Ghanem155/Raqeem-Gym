import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/subscriptions_repository.dart';
import 'package:equatable/equatable.dart';

class UnfreezeSubscriptionParams extends Equatable {
  final int memberId;

  const UnfreezeSubscriptionParams({required this.memberId});

  @override
  List<Object?> get props => [memberId];
}

class UnfreezeSubscription implements UseCase<Unit, UnfreezeSubscriptionParams> {
  final SubscriptionsRepository repository;

  UnfreezeSubscription(this.repository);

  @override
  Future<Either<Failure, Unit>> call(UnfreezeSubscriptionParams params) async {
    return await repository.unfreezeSubscription(params.memberId);
  }
}
