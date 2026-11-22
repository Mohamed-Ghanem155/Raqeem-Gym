import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/bi_dashboard_data.dart';

abstract class BiRepository {
  Future<Either<Failure, BiDashboardData>> getBiDashboardData();
}
