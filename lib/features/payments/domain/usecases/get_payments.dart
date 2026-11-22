import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/payment.dart';
import '../repositories/payments_repository.dart';

class GetPayments implements UseCase<List<Payment>, NoParams> {
  final PaymentsRepository repository;

  GetPayments(this.repository);

  @override
  Future<Either<Failure, List<Payment>>> call(NoParams params) async {
    return await repository.getPayments();
  }
}
