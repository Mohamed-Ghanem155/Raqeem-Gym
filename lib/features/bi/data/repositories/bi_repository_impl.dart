import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/error/exceptions.dart';
import '../../domain/entities/bi_dashboard_data.dart';
import '../../domain/repositories/bi_repository.dart';
import '../datasources/bi_local_data_source.dart';

class BiRepositoryImpl implements BiRepository {
  final BiLocalDataSource localDataSource;

  BiRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, BiDashboardData>> getBiDashboardData() async {
    try {
      final data = await localDataSource.getBiDashboardData();
      return Right(data);
    } on DatabaseException {
      return Left(DatabaseFailure('حدث خطأ أثناء حساب مؤشرات ذكاء الأعمال'));
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
