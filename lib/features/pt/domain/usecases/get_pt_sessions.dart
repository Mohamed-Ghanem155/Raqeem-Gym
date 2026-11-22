import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/pt_session.dart';
import '../repositories/pt_repository.dart';

class GetPtSessions implements UseCase<List<PtSession>, int> {
  final PtRepository repository;

  GetPtSessions(this.repository);

  @override
  Future<Either<Failure, List<PtSession>>> call(int ptSubscriptionId) async {
    return await repository.getPtSessions(ptSubscriptionId);
  }
}
