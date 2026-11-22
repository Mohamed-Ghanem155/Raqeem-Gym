import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../repositories/pt_repository.dart';

class DeductPtSessionParams extends Equatable {
  final int ptSubscriptionId;
  final String notes;

  const DeductPtSessionParams({required this.ptSubscriptionId, this.notes = ''});

  @override
  List<Object?> get props => [ptSubscriptionId, notes];
}

class DeductPtSession implements UseCase<Unit, DeductPtSessionParams> {
  final PtRepository repository;

  DeductPtSession(this.repository);

  @override
  Future<Either<Failure, Unit>> call(DeductPtSessionParams params) async {
    return await repository.deductPtSession(params.ptSubscriptionId, params.notes);
  }
}
