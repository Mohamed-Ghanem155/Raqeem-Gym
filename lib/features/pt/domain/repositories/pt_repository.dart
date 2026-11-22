import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/trainer.dart';
import '../entities/pt_subscription.dart';
import '../entities/pt_session.dart';

abstract class PtRepository {
  Future<Either<Failure, List<Trainer>>> getTrainers();
  Future<Either<Failure, Unit>> addTrainer(Trainer trainer);
  Future<Either<Failure, Unit>> updateTrainer(Trainer trainer);
  Future<Either<Failure, Unit>> deleteTrainer(int id);

  Future<Either<Failure, List<PtSubscription>>> getPtSubscriptions();
  Future<Either<Failure, Unit>> addPtSubscription(PtSubscription subscription);
  Future<Either<Failure, Unit>> deductPtSession(int ptSubscriptionId, String notes);
  Future<Either<Failure, List<PtSession>>> getPtSessions(int ptSubscriptionId);
}
