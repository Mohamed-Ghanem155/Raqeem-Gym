import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/error/failures.dart';
import '../../domain/entities/subscription.dart';
import '../../domain/repositories/subscriptions_repository.dart';
import '../datasources/subscriptions_local_data_source.dart';

class SubscriptionsRepositoryImpl implements SubscriptionsRepository {
  final SubscriptionsLocalDataSource localDataSource;

  SubscriptionsRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<Subscription>>> getSubscriptions() async {
    try {
      final models = await localDataSource.getSubscriptions();
      return Right(models.map((model) => model.toEntity()).toList());
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> renewSubscription(int memberId, String newType, double price, String newEndDate, {String paymentMethod = 'نقدي'}) async {
    try {
      await localDataSource.renewSubscription(memberId, newType, price, newEndDate, paymentMethod: paymentMethod);
      return const Right(unit);
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> freezeSubscription(int memberId, int freezeDays, String reason) async {
    try {
      await localDataSource.freezeSubscription(memberId, freezeDays, reason);
      return const Right(unit);
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> unfreezeSubscription(int memberId) async {
    try {
      await localDataSource.unfreezeSubscription(memberId);
      return const Right(unit);
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }
}
