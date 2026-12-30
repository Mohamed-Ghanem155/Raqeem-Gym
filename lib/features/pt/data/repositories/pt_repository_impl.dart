import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/error/failures.dart';
import '../../domain/entities/trainer.dart';
import '../../domain/entities/pt_subscription.dart';
import '../../domain/entities/pt_session.dart';
import '../../domain/repositories/pt_repository.dart';
import '../datasources/pt_local_data_source.dart';
import '../models/trainer_model.dart';
import '../models/pt_subscription_model.dart';

class PtRepositoryImpl implements PtRepository {
  final PtLocalDataSource localDataSource;

  PtRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<Trainer>>> getTrainers() async {
    try {
      final models = await localDataSource.getTrainers();
      return Right(models.map((m) => m.toEntity()).toList());
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Unit>> addTrainer(Trainer trainer) async {
    try {
      await localDataSource.addTrainer(TrainerModel.fromEntity(trainer));
      return const Right(unit);
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Unit>> updateTrainer(Trainer trainer) async {
    try {
      await localDataSource.updateTrainer(TrainerModel.fromEntity(trainer));
      return const Right(unit);
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteTrainer(int id) async {
    try {
      await localDataSource.deleteTrainer(id);
      return const Right(unit);
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<PtSubscription>>> getPtSubscriptions() async {
    try {
      final models = await localDataSource.getPtSubscriptions();
      return Right(models.map((m) => m.toEntity()).toList());
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Unit>> addPtSubscription(PtSubscription subscription) async {
    try {
      await localDataSource.addPtSubscription(
        PtSubscriptionModel(
          memberId: subscription.memberId,
          memberName: subscription.memberName,
          memberPhone: subscription.memberPhone,
          trainerId: subscription.trainerId,
          trainerName: subscription.trainerName,
          packageType: subscription.packageType,
          totalSessions: subscription.totalSessions,
          price: subscription.price,
          startDate: subscription.startDate,
          endDate: subscription.endDate,
          notes: subscription.notes,
          paymentMethod: subscription.paymentMethod,
        ),
      );
      return const Right(unit);
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Unit>> deductPtSession(int ptSubscriptionId, String notes) async {
    try {
      await localDataSource.deductPtSession(ptSubscriptionId, notes);
      return const Right(unit);
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<PtSession>>> getPtSessions(int ptSubscriptionId) async {
    try {
      final models = await localDataSource.getPtSessions(ptSubscriptionId);
      return Right(models.map((m) => m.toEntity()).toList());
    } on core.DatabaseException catch (e) {
      return Left(DatabaseFailure(e.message));
    }
  }
}
