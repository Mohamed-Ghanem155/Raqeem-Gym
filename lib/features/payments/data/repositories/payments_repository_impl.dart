import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart' as core;
import '../../../../core/error/failures.dart';
import '../../domain/entities/payment.dart';
import '../../domain/repositories/payments_repository.dart';
import '../datasources/payments_local_data_source.dart';
import '../models/payment_model.dart';

class PaymentsRepositoryImpl implements PaymentsRepository {
  final PaymentsLocalDataSource localDataSource;

  PaymentsRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<Payment>>> getPayments() async {
    try {
      final models = await localDataSource.getPayments();
      return Right(models.map((model) => model.toEntity()).toList());
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> addPayment(Payment payment) async {
    try {
      final model = PaymentModel.fromEntity(payment);
      await localDataSource.addPayment(model);
      return const Right(unit);
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }

  @override
  Future<Either<Failure, Unit>> deletePayment(int id) async {
    try {
      await localDataSource.deletePayment(id);
      return const Right(unit);
    } on core.DatabaseException {
      return Left(DatabaseFailure());
    }
  }
}
