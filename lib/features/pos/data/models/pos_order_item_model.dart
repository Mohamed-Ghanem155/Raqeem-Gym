import '../../domain/entities/pos_order_item.dart';

class PosOrderItemModel extends PosOrderItem {
  const PosOrderItemModel({
    super.id,
    super.orderId,
    required super.productId,
    required super.productName,
    required super.quantity,
    required super.unitPrice,
    required super.unitCost,
    required super.subtotal,
  });

  factory PosOrderItemModel.fromEntity(PosOrderItem item) {
    return PosOrderItemModel(
      id: item.id,
      orderId: item.orderId,
      productId: item.productId,
      productName: item.productName,
      quantity: item.quantity,
      unitPrice: item.unitPrice,
      unitCost: item.unitCost,
      subtotal: item.subtotal,
    );
  }

  factory PosOrderItemModel.fromMap(Map<String, dynamic> map) {
    return PosOrderItemModel(
      id: map['id'] as int?,
      orderId: map['orderId'] as int?,
      productId: (map['productId'] as num).toInt(),
      productName: map['productName'] as String,
      quantity: (map['quantity'] as num).toInt(),
      unitPrice: (map['unitPrice'] as num).toDouble(),
      unitCost: (map['unitCost'] as num?)?.toDouble() ?? 0.0,
      subtotal: (map['subtotal'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'productId': productId,
      'productName': productName,
      'quantity': quantity,
      'unitPrice': unitPrice,
      'unitCost': unitCost,
      'subtotal': subtotal,
    };
    if (id != null) {
      map['id'] = id;
    }
    if (orderId != null) {
      map['orderId'] = orderId;
    }
    return map;
  }
}
