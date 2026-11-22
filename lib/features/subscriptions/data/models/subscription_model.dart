import '../../domain/entities/subscription.dart';

class SubscriptionModel {
  final int? id;
  final int memberId;
  final String memberName;
  final String? memberCode;
  final String type;
  final String startDate;
  final String endDate;
  final double price;
  final String status;

  const SubscriptionModel({
    this.id,
    required this.memberId,
    required this.memberName,
    this.memberCode,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.price,
    required this.status,
  });

  factory SubscriptionModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionModel(
      id: json['id'] as int?,
      memberId: (json['memberId'] ?? json['id']) as int? ?? 0,
      memberName: (json['memberName'] ?? json['name']) as String? ?? '',
      memberCode: json['memberCode'] as String?,
      type: (json['type'] ?? json['subscriptionType']) as String? ?? '',
      startDate: json['startDate'] as String? ?? '',
      endDate: json['endDate'] as String? ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      status: json['status'] as String? ?? 'نشط',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'memberId': memberId,
      'memberName': memberName,
      'memberCode': memberCode,
      'type': type,
      'startDate': startDate,
      'endDate': endDate,
      'price': price,
      'status': status,
    };
  }

  Subscription toEntity() {
    return Subscription(
      id: id,
      memberId: memberId,
      memberName: memberName,
      memberCode: memberCode,
      type: type,
      startDate: startDate,
      endDate: endDate,
      price: price,
      status: status,
    );
  }
}
