import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/bi_dashboard_data.dart';
import '../repositories/bi_repository.dart';

class GetBiDashboardData implements UseCase<BiDashboardData, NoParams> {
  final BiRepository repository;

  GetBiDashboardData(this.repository);

  @override
  Future<Either<Failure, BiDashboardData>> call(NoParams params) async {
    return await repository.getBiDashboardData();
  }
}
