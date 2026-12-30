import '../../domain/entities/pt_subscription.dart';

class PtSubscriptionModel {
  final int? id;
  final int memberId;
  final String memberName;
  final String? memberPhone;
  final String? memberCode;
  final int trainerId;
  final String trainerName;
  final String packageType;
  final int totalSessions;
  final int completedSessions;
  final double price;
  final String startDate;
  final String endDate;
  final String status;
  final String? notes;
  final String paymentMethod;

  const PtSubscriptionModel({
    this.id,
    required this.memberId,
    required this.memberName,
    this.memberPhone,
    this.memberCode,
    required this.trainerId,
    required this.trainerName,
    required this.packageType,
    required this.totalSessions,
    this.completedSessions = 0,
    required this.price,
    required this.startDate,
    required this.endDate,
    this.status = 'نشط',
    this.notes,
    this.paymentMethod = 'نقدي',
  });

  factory PtSubscriptionModel.fromJson(Map<String, dynamic> json) {
    return PtSubscriptionModel(
      id: json['id'] as int?,
      memberId: json['memberId'] as int,
      memberName: json['memberName'] as String? ?? 'عضو',
      memberPhone: json['memberPhone'] as String?,
      memberCode: json['memberCode'] as String?,
      trainerId: json['trainerId'] as int,
      trainerName: json['trainerName'] as String? ?? 'مدرب',
      packageType: json['packageType'] as String,
      totalSessions: (json['totalSessions'] as num).toInt(),
      completedSessions: (json['completedSessions'] as num?)?.toInt() ?? 0,
      price: (json['price'] as num).toDouble(),
      startDate: json['startDate'] as String,
      endDate: json['endDate'] as String,
      status: (json['status'] as String?) ?? 'نشط',
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'memberId': memberId,
      'trainerId': trainerId,
      'packageType': packageType,
      'totalSessions': totalSessions,
      'completedSessions': completedSessions,
      'price': price,
      'startDate': startDate,
      'endDate': endDate,
      'status': status,
      'notes': notes,
    };
  }

  PtSubscription toEntity() {
    return PtSubscription(
      id: id,
      memberId: memberId,
      memberName: memberName,
      memberPhone: memberPhone,
      memberCode: memberCode,
      trainerId: trainerId,
      trainerName: trainerName,
      packageType: packageType,
      totalSessions: totalSessions,
      completedSessions: completedSessions,
      price: price,
      startDate: startDate,
      endDate: endDate,
      status: status,
      notes: notes,
      paymentMethod: paymentMethod,
    );
  }
}
