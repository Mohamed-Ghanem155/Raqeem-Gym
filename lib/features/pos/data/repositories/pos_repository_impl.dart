import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/pos_order.dart';
import '../../domain/entities/pos_metrics.dart';
import '../../domain/repositories/pos_repository.dart';
import '../datasources/pos_local_data_source.dart';
import '../models/product_model.dart';
import '../models/pos_order_model.dart';

class PosRepositoryImpl implements PosRepository {
  final PosLocalDataSource localDataSource;

  PosRepositoryImpl({required this.localDataSource});

  @override
  Future<Either<Failure, List<Product>>> getProducts({String? query, String? category}) async {
    try {
      final products = await localDataSource.getProducts(query: query, category: category);
      return Right(products);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, Product?>> getProductByBarcode(String barcode) async {
    try {
      final product = await localDataSource.getProductByBarcode(barcode);
      return Right(product);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, int>> addProduct(Product product) async {
    try {
      final id = await localDataSource.addProduct(ProductModel.fromEntity(product));
      return Right(id);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, Unit>> updateProduct(Product product) async {
    try {
      await localDataSource.updateProduct(ProductModel.fromEntity(product));
      return const Right(unit);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, Unit>> deleteProduct(int productId) async {
    try {
      await localDataSource.deleteProduct(productId);
      return const Right(unit);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, Unit>> restockProduct({
    required int productId,
    required int addedQuantity,
    required double totalCost,
    required bool deductFromTreasury,
  }) async {
    try {
      await localDataSource.restockProduct(
        productId: productId,
        addedQuantity: addedQuantity,
        totalCost: totalCost,
        deductFromTreasury: deductFromTreasury,
      );
      return const Right(unit);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, PosOrder>> createOrder(PosOrder order) async {
    try {
      final createdOrder = await localDataSource.createOrder(PosOrderModel.fromEntity(order));
      return Right(createdOrder);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, PosOrder>> updateOrder(PosOrder order) async {
    try {
      final updatedOrder = await localDataSource.updateOrder(order);
      return Right(updatedOrder);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, PosOrder>> collectRemaining({
    required int orderId,
    required double amount,
    required String paymentMethod,
  }) async {
    try {
      final updated = await localDataSource.collectRemaining(
        orderId: orderId,
        amount: amount,
        paymentMethod: paymentMethod,
      );
      return Right(updated);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  /// رسائل مصدر البيانات العربية توصل للكاشير زي ما هي من غير زوائد.
  String _cleanMessage(Object e) {
    var text = e.toString();
    if (text.startsWith('Exception: ')) text = text.substring(11);
    // خطأ قاعدة خام (زي تكرار قيد) ما يوصلش للكاشير بصيغته التقنية.
    if (text.contains('UNIQUE constraint') && text.contains('barcode')) {
      return 'الباركود مستخدم في صنف تاني — غيّر الباركود';
    }
    return text;
  }

  @override
  Future<Either<Failure, Unit>> voidOrder(int orderId, {String? reason}) async {
    try {
      await localDataSource.voidOrder(orderId, reason: reason);
      return const Right(unit);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, List<PosOrder>>> getOrders({String? date, String? query}) async {
    try {
      final orders = await localDataSource.getOrders(date: date, query: query);
      return Right(orders);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }

  @override
  Future<Either<Failure, PosMetrics>> getPosMetrics() async {
    try {
      final metrics = await localDataSource.getPosMetrics();
      return Right(metrics);
    } catch (e) {
      return Left(DatabaseFailure(_cleanMessage(e)));
    }
  }
}
