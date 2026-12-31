import 'package:equatable/equatable.dart';
import '../../domain/entities/product.dart';
import '../../domain/entities/pos_order.dart';

abstract class PosEvent extends Equatable {
  const PosEvent();

  @override
  List<Object?> get props => [];
}

class LoadPosData extends PosEvent {}

class FilterByCategory extends PosEvent {
  final String category;
  const FilterByCategory(this.category);

  @override
  List<Object?> get props => [category];
}

class SearchProducts extends PosEvent {
  final String query;
  const SearchProducts(this.query);

  @override
  List<Object?> get props => [query];
}

class ScanBarcode extends PosEvent {
  final String barcode;
  const ScanBarcode(this.barcode);

  @override
  List<Object?> get props => [barcode];
}

class AddToCart extends PosEvent {
  final Product product;
  const AddToCart(this.product);

  @override
  List<Object?> get props => [product];
}

class RemoveFromCart extends PosEvent {
  final int productId;
  const RemoveFromCart(this.productId);

  @override
  List<Object?> get props => [productId];
}

class UpdateCartQuantity extends PosEvent {
  final int productId;
  final int delta;
  const UpdateCartQuantity(this.productId, this.delta);

  @override
  List<Object?> get props => [productId, delta];
}

class ClearCart extends PosEvent {}

class SetDiscount extends PosEvent {
  final double discount;
  const SetDiscount(this.discount);

  @override
  List<Object?> get props => [discount];
}

class SelectCustomer extends PosEvent {
  final int? memberId;
  final String name;
  final String? phone;
  const SelectCustomer({this.memberId, required this.name, this.phone});

  @override
  List<Object?> get props => [memberId, name, phone];
}

class CheckoutOrder extends PosEvent {
  final String paymentMethod;
  final String? notes;
  final double? paidAmount;

  const CheckoutOrder({
    required this.paymentMethod,
    this.notes,
    this.paidAmount,
  });

  @override
  List<Object?> get props => [paymentMethod, notes, paidAmount];
}

class SaveProduct extends PosEvent {
  final Product product;

  /// نتيجة الحفظ للديالوج: null = اتحفظ، غير كده رسالة الخطأ العربية.
  /// من غيرها الديالوج كان بيقفل فورًا والرفض (باركود مكرر) يضيع صامتًا.
  final void Function(String? error)? onDone;
  const SaveProduct(this.product, {this.onDone});

  @override
  List<Object?> get props => [product];
}

class DeleteProductEvent extends PosEvent {
  final int productId;
  const DeleteProductEvent(this.productId);

  @override
  List<Object?> get props => [productId];
}

class RestockProductEvent extends PosEvent {
  final int productId;
  final int addedQuantity;
  final double totalCost;
  final bool deductFromTreasury;

  const RestockProductEvent({
    required this.productId,
    required this.addedQuantity,
    required this.totalCost,
    required this.deductFromTreasury,
  });

  @override
  List<Object?> get props => [productId, addedQuantity, totalCost, deductFromTreasury];
}

class FilterOrdersEvent extends PosEvent {
  final String? date;
  final String? query;
  const FilterOrdersEvent({this.date, this.query});

  @override
  List<Object?> get props => [date, query];
}

class VoidOrderEvent extends PosEvent {
  final int orderId;
  final String? reason;
  const VoidOrderEvent({required this.orderId, this.reason});

  @override
  List<Object?> get props => [orderId, reason];
}

class UpdateOrderEvent extends PosEvent {
  final PosOrder order;

  /// الكاشير علّم صراحة إن العميل دفع فرق الزيادة دلوقتي — بس ساعتها
  /// يتحصّل الباقي ويتسجل في الخزينة. من غيرها الفرق يفضل دين.
  final bool collectDifference;

  const UpdateOrderEvent({required this.order, this.collectDifference = false});

  @override
  List<Object?> get props => [order, collectDifference];
}

class CollectRemainingEvent extends PosEvent {
  final int orderId;
  final double amount;
  final String paymentMethod;

  const CollectRemainingEvent({
    required this.orderId,
    required this.amount,
    required this.paymentMethod,
  });

  @override
  List<Object?> get props => [orderId, amount, paymentMethod];
}
