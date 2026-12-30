import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/subscription.dart';

abstract class SubscriptionsRepository {
  Future<Either<Failure, List<Subscription>>> getSubscriptions();
  Future<Either<Failure, Unit>> renewSubscription(int memberId, String newType, double price, String newEndDate, {String paymentMethod = 'نقدي'});
  Future<Either<Failure, Unit>> freezeSubscription(int memberId, int freezeDays, String reason);
  Future<Either<Failure, Unit>> unfreezeSubscription(int memberId);
}
