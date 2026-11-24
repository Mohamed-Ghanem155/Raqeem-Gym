import 'package:equatable/equatable.dart';

class Payment extends Equatable {
  final int? id;
  final int? memberId;
  final String description;
  final double amount;
  final String date;
  final String type; // 'إيراد' (Income) or 'مصروف' (Expense)
  final String paymentMethod; // نقدي / فيزا / انستاباي / محفظة

  const Payment({
    this.id,
    this.memberId,
    required this.description,
    required this.amount,
    required this.date,
    required this.type,
    this.paymentMethod = 'نقدي',
  });

  @override
  List<Object?> get props => [id, memberId, description, amount, date, type, paymentMethod];
}
