import 'package:equatable/equatable.dart';

class Member extends Equatable {
  final int? id;
  final String? code;
  final String name;
  final String? phone;
  final double? height;
  final double? weight;
  final String? trainingProgram;
  final String? notes;

  final String subscriptionType;
  final String startDate;
  final String endDate;
  final String status;
  final double? initialPrice;
  // طريقة دفع الاشتراك الأول (للتسجيل في الخزينة بس، مش عمود في جدول الأعضاء)
  final String paymentMethod;
  // 'live' عمل يومي، 'ledger' منقول من دفتر ورقي بتاريخ أصلي.
  final String entrySource;
  // التاريخ والوقت الأصليان في الدفتر (ISO) عند النقل، وإلا null.
  final String? originalDateTime;
  // إجمالي سعر الاشتراك إن اختلف عن المدفوع (نقل دفتر: مدفوع + متبقي).
  final double? subscriptionPrice;
  // تاريخ ووقت الدفع الفعليان (ISO) إن اختلفا عن بدء الاشتراك:
  // اشتراك بادئ يوم 23 والدفع النهاردة → الفلوس في يوم الدفع.
  final String? paymentDateTime;

  const Member({
    this.id,
    this.code,
    required this.name,
    this.phone,
    this.height,
    this.weight,
    this.trainingProgram,
    this.notes,
    required this.subscriptionType,
    required this.startDate,
    required this.endDate,
    required this.status,
    this.initialPrice,
    this.paymentMethod = 'نقدي',
    this.entrySource = 'live',
    this.originalDateTime,
    this.subscriptionPrice,
    this.paymentDateTime,
  });

  @override
  List<Object?> get props => [
    id,
    code,
    name,
    phone,
    height,
    weight,
    trainingProgram,
    notes,
    subscriptionType,
    startDate,
    endDate,
    status,
    initialPrice,
    paymentMethod,
    entrySource,
    originalDateTime,
    subscriptionPrice,
    paymentDateTime,
  ];
}
