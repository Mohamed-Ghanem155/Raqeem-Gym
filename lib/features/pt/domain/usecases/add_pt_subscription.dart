import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/pt_subscription.dart';
import '../repositories/pt_repository.dart';

class AddPtSubscription implements UseCase<Unit, PtSubscription> {
  final PtRepository repository;

  AddPtSubscription(this.repository);

  @override
  Future<Either<Failure, Unit>> call(PtSubscription subscription) async {
    return await repository.addPtSubscription(subscription);
  }
}
