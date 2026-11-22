import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/payment.dart';
import '../repositories/payments_repository.dart';

class AddPayment implements UseCase<Unit, Payment> {
  final PaymentsRepository repository;

  AddPayment(this.repository);

  @override
  Future<Either<Failure, Unit>> call(Payment params) async {
    return await repository.addPayment(params);
  }
}
