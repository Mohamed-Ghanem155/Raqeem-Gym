import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/payment.dart';

abstract class PaymentsRepository {
  Future<Either<Failure, List<Payment>>> getPayments();
  Future<Either<Failure, Unit>> addPayment(Payment payment);
  Future<Either<Failure, Unit>> deletePayment(int id);
}
