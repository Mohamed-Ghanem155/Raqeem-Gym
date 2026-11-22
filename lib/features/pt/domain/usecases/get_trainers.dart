import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/trainer.dart';
import '../repositories/pt_repository.dart';

class GetTrainers implements UseCase<List<Trainer>, NoParams> {
  final PtRepository repository;

  GetTrainers(this.repository);

  @override
  Future<Either<Failure, List<Trainer>>> call(NoParams params) async {
    return await repository.getTrainers();
  }
}
