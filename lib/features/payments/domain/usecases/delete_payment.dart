import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/payments_repository.dart';

class DeletePayment implements UseCase<Unit, int> {
  final PaymentsRepository repository;

  DeletePayment(this.repository);

  @override
  Future<Either<Failure, Unit>> call(int params) async {
    return await repository.deletePayment(params);
  }
}
