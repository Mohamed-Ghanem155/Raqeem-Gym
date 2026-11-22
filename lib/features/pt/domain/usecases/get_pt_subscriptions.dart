import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/pt_subscription.dart';
import '../repositories/pt_repository.dart';

class GetPtSubscriptions implements UseCase<List<PtSubscription>, NoParams> {
  final PtRepository repository;

  GetPtSubscriptions(this.repository);

  @override
  Future<Either<Failure, List<PtSubscription>>> call(NoParams params) async {
    return await repository.getPtSubscriptions();
  }
}
