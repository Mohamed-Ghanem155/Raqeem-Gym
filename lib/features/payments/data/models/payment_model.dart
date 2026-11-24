import '../../domain/entities/payment.dart';

class PaymentModel {
  final int? id;
  final int? memberId;
  final String description;
  final double amount;
  final String date;
  final String type;
  final String? createdAt;
  final String? paymentMethod;

  const PaymentModel({
    this.id,
    this.memberId,
    required this.description,
    required this.amount,
    required this.date,
    required this.type,
    this.createdAt,
    this.paymentMethod,
  });

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: json['id'] as int?,
      memberId: json['memberId'] as int?,
      description: json['description'] as String,
      amount: (json['amount'] as num).toDouble(),
      date: json['date'] as String,
      type: json['type'] as String,
      createdAt: json['createdAt'] as String?,
      paymentMethod: json['paymentMethod'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'memberId': memberId,
      'description': description,
      'amount': amount,
      'date': date,
      'type': type,
      'createdAt': createdAt ?? DateTime.now().toIso8601String(),
      'paymentMethod': paymentMethod ?? 'نقدي',
    };
  }

  Payment toEntity() {
    return Payment(
      id: id,
      memberId: memberId,
      description: description,
      amount: amount,
      date: date,
      type: type,
      paymentMethod: paymentMethod ?? 'نقدي',
    );
  }

  factory PaymentModel.fromEntity(Payment entity) {
    return PaymentModel(
      id: entity.id,
      memberId: entity.memberId,
      description: entity.description,
      amount: entity.amount,
      date: entity.date,
      type: entity.type,
      paymentMethod: entity.paymentMethod,
    );
  }
}
