import '../../domain/entities/pos_order.dart';
import '../../domain/entities/pos_order_item.dart';

class PosOrderModel extends PosOrder {
  const PosOrderModel({
    super.id,
    required super.orderNumber,
    super.memberId,
    required super.customerName,
    required super.totalAmount,
    required super.totalCost,
    super.discount = 0.0,
    required super.paidAmount,
    super.receivedAmount,
    super.remainingAmount = 0.0,
    super.paymentMethod = 'نقدي',
    required super.date,
    required super.time,
    super.notes,
    super.status = 'completed',
    super.voidedAt,
    super.voidReason,
    super.items = const [],
  });

  factory PosOrderModel.fromEntity(PosOrder order) {
    return PosOrderModel(
      id: order.id,
      orderNumber: order.orderNumber,
      memberId: order.memberId,
      customerName: order.customerName,
      totalAmount: order.totalAmount,
      totalCost: order.totalCost,
      discount: order.discount,
      paidAmount: order.paidAmount,
      receivedAmount: order.receivedAmount,
      remainingAmount: order.remainingAmount,
      paymentMethod: order.paymentMethod,
      date: order.date,
      time: order.time,
      notes: order.notes,
      status: order.status,
      voidedAt: order.voidedAt,
      voidReason: order.voidReason,
      items: order.items,
    );
  }

  factory PosOrderModel.fromMap(Map<String, dynamic> map, {List<PosOrderItem> items = const []}) {
    return PosOrderModel(
      id: map['id'] as int?,
      orderNumber: map['orderNumber'] as String,
      memberId: map['memberId'] as int?,
      customerName: map['customerName'] as String,
      totalAmount: (map['totalAmount'] as num).toDouble(),
      totalCost: (map['totalCost'] as num?)?.toDouble() ?? 0.0,
      discount: (map['discount'] as num?)?.toDouble() ?? 0.0,
      paidAmount: (map['paidAmount'] as num).toDouble(),
      receivedAmount: (map['receivedAmount'] as num?)?.toDouble(),
      remainingAmount: (map['remainingAmount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: (map['paymentMethod'] as String?) ?? 'نقدي',
      date: map['date'] as String,
      time: map['time'] as String,
      notes: map['notes'] as String?,
      status: (map['status'] as String?) ?? 'completed',
      voidedAt: map['voidedAt'] as String?,
      voidReason: map['voidReason'] as String?,
      items: items,
    );
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'orderNumber': orderNumber,
      'memberId': memberId,
      'customerName': customerName,
      'totalAmount': totalAmount,
      'totalCost': totalCost,
      'discount': discount,
      'paidAmount': paidAmount,
      'receivedAmount': receivedAmount,
      'remainingAmount': remainingAmount,
      'paymentMethod': paymentMethod,
      'date': date,
      'time': time,
      'notes': notes,
      'status': status,
    };
    if (id != null) {
      map['id'] = id;
    }
    return map;
  }
}
