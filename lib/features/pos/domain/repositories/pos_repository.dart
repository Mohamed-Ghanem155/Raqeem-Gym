import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/product.dart';
import '../entities/pos_order.dart';
import '../entities/pos_metrics.dart';

abstract class PosRepository {
  Future<Either<Failure, List<Product>>> getProducts({String? query, String? category});
  Future<Either<Failure, Product?>> getProductByBarcode(String barcode);
  Future<Either<Failure, int>> addProduct(Product product);
  Future<Either<Failure, Unit>> updateProduct(Product product);
  Future<Either<Failure, Unit>> deleteProduct(int productId);
  Future<Either<Failure, Unit>> restockProduct({
    required int productId,
    required int addedQuantity,
    required double totalCost,
    required bool deductFromTreasury,
  });
  Future<Either<Failure, PosOrder>> createOrder(PosOrder order);
  Future<Either<Failure, PosOrder>> updateOrder(PosOrder order);
  Future<Either<Failure, PosOrder>> collectRemaining({
    required int orderId,
    required double amount,
    required String paymentMethod,
  });
  Future<Either<Failure, Unit>> voidOrder(int orderId, {String? reason});
  Future<Either<Failure, List<PosOrder>>> getOrders({String? date, String? query});
  Future<Either<Failure, PosMetrics>> getPosMetrics();
}
