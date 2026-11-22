import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/pt_repository.dart';

class DeleteTrainer implements UseCase<Unit, int> {
  final PtRepository repository;

  DeleteTrainer(this.repository);

  @override
  Future<Either<Failure, Unit>> call(int id) async {
    return await repository.deleteTrainer(id);
  }
}
