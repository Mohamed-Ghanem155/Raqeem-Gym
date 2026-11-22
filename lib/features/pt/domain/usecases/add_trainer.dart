import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/trainer.dart';
import '../repositories/pt_repository.dart';

class AddTrainer implements UseCase<Unit, Trainer> {
  final PtRepository repository;

  AddTrainer(this.repository);

  @override
  Future<Either<Failure, Unit>> call(Trainer trainer) async {
    return await repository.addTrainer(trainer);
  }
}
