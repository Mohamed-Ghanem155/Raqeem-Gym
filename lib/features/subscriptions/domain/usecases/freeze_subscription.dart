import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/subscriptions_repository.dart';
import 'package:equatable/equatable.dart';

class FreezeSubscriptionParams extends Equatable {
  final int memberId;
  final int freezeDays;
  final String reason;

  const FreezeSubscriptionParams({
    required this.memberId,
    required this.freezeDays,
    required this.reason,
  });

  @override
  List<Object?> get props => [memberId, freezeDays, reason];
}

class FreezeSubscription implements UseCase<Unit, FreezeSubscriptionParams> {
  final SubscriptionsRepository repository;

  FreezeSubscription(this.repository);

  @override
  Future<Either<Failure, Unit>> call(FreezeSubscriptionParams params) async {
    return await repository.freezeSubscription(params.memberId, params.freezeDays, params.reason);
  }
}
