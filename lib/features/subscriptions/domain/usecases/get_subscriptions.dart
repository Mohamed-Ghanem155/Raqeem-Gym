import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/subscription.dart';
import '../repositories/subscriptions_repository.dart';

class GetSubscriptions implements UseCase<List<Subscription>, NoParams> {
  final SubscriptionsRepository repository;

  GetSubscriptions(this.repository);

  @override
  Future<Either<Failure, List<Subscription>>> call(NoParams params) async {
    return await repository.getSubscriptions();
  }
}
