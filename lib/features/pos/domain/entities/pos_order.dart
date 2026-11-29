import 'package:equatable/equatable.dart';
import 'pos_order_item.dart';

class PosOrder extends Equatable {
  final int? id;
  final String orderNumber;
  final int? memberId;
  final String customerName;
  final double totalAmount;
  final double totalCost;
  final double discount;
  final double paidAmount;
  final double remainingAmount;
  final String paymentMethod; // 'نقدي', 'انستاباي', 'محفظة'
  final String date;
  final String time;
  final String? notes;
  final String status; // 'completed', 'voided'
  final String? voidedAt;
  final String? voidReason;
  final List<PosOrderItem> items;

  const PosOrder({
    this.id,
    required this.orderNumber,
    this.memberId,
    required this.customerName,
    required this.totalAmount,
    required this.totalCost,
    this.discount = 0.0,
    required this.paidAmount,
    this.remainingAmount = 0.0,
    this.paymentMethod = 'نقدي',
    required this.date,
    required this.time,
    this.notes,
    this.status = 'completed',
    this.voidedAt,
    this.voidReason,
    this.items = const [],
  });

  bool get isVoided => status == 'voided';

  double get netProfit => paidAmount - totalCost;

  PosOrder copyWith({
    int? id,
    String? orderNumber,
    int? memberId,
    String? customerName,
    double? totalAmount,
    double? totalCost,
    double? discount,
    double? paidAmount,
    double? remainingAmount,
    String? paymentMethod,
    String? date,
    String? time,
    String? notes,
    String? status,
    String? voidedAt,
    String? voidReason,
    List<PosOrderItem>? items,
  }) {
    return PosOrder(
      id: id ?? this.id,
      orderNumber: orderNumber ?? this.orderNumber,
      memberId: memberId ?? this.memberId,
      customerName: customerName ?? this.customerName,
      totalAmount: totalAmount ?? this.totalAmount,
      totalCost: totalCost ?? this.totalCost,
      discount: discount ?? this.discount,
      paidAmount: paidAmount ?? this.paidAmount,
      remainingAmount: remainingAmount ?? this.remainingAmount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      date: date ?? this.date,
      time: time ?? this.time,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      voidedAt: voidedAt ?? this.voidedAt,
      voidReason: voidReason ?? this.voidReason,
      items: items ?? this.items,
    );
  }

  @override
  List<Object?> get props => [
        id,
        orderNumber,
        memberId,
        customerName,
        totalAmount,
        totalCost,
        discount,
        paidAmount,
        remainingAmount,
        paymentMethod,
        date,
        time,
        notes,
        status,
        voidedAt,
        voidReason,
        items,
      ];
}
