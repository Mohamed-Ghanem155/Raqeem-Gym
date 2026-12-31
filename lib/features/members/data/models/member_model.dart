import '../../domain/entities/member.dart';

class MemberModel {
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
  final String paymentMethod;
  final String entrySource;
  final String? originalDateTime;
  final double? subscriptionPrice;
  final String? paymentDateTime;

  const MemberModel({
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

  factory MemberModel.fromJson(Map<String, dynamic> json) {
    return MemberModel(
      id: json['id'] as int?,
      code: json['code'] as String?,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      height: json['height'] != null
          ? (json['height'] as num).toDouble()
          : null,
      weight: json['weight'] != null
          ? (json['weight'] as num).toDouble()
          : null,
      trainingProgram: json['trainingProgram'] as String?,
      notes: json['notes'] as String?,
      subscriptionType: json['subscriptionType'] as String,
      startDate: json['startDate'] as String,
      endDate: json['endDate'] as String,
      status: json['status'] as String,
      initialPrice: json['initialPrice'] != null
          ? (json['initialPrice'] as num).toDouble()
          : null,
      entrySource: json['entrySource'] as String? ?? 'live',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'phone': phone,
      'height': height,
      'weight': weight,
      'trainingProgram': trainingProgram,
      'notes': notes,
      'subscriptionType': subscriptionType,
      'startDate': startDate,
      'endDate': endDate,
      'status': status,
    };
  }

  MemberModel copyWith({
    int? id,
    String? code,
    String? name,
    String? phone,
    double? height,
    double? weight,
    String? trainingProgram,
    String? notes,
    String? subscriptionType,
    String? startDate,
    String? endDate,
    String? status,
    double? initialPrice,
    String? paymentMethod,
    String? entrySource,
    String? originalDateTime,
    double? subscriptionPrice,
    String? paymentDateTime,
  }) {
    return MemberModel(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      height: height ?? this.height,
      weight: weight ?? this.weight,
      trainingProgram: trainingProgram ?? this.trainingProgram,
      notes: notes ?? this.notes,
      subscriptionType: subscriptionType ?? this.subscriptionType,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      status: status ?? this.status,
      initialPrice: initialPrice ?? this.initialPrice,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      entrySource: entrySource ?? this.entrySource,
      originalDateTime: originalDateTime ?? this.originalDateTime,
      subscriptionPrice: subscriptionPrice ?? this.subscriptionPrice,
      paymentDateTime: paymentDateTime ?? this.paymentDateTime,
    );
  }

  Member toEntity() {
    return Member(
      id: id,
      code: code,
      name: name,
      phone: phone,
      height: height,
      weight: weight,
      trainingProgram: trainingProgram,
      notes: notes,
      subscriptionType: subscriptionType,
      startDate: startDate,
      endDate: endDate,
      status: status,
      initialPrice: initialPrice,
      paymentMethod: paymentMethod,
      entrySource: entrySource,
      originalDateTime: originalDateTime,
      subscriptionPrice: subscriptionPrice,
      paymentDateTime: paymentDateTime,
    );
  }

  factory MemberModel.fromEntity(Member entity) {
    return MemberModel(
      id: entity.id,
      code: entity.code,
      name: entity.name,
      phone: entity.phone,
      height: entity.height,
      weight: entity.weight,
      trainingProgram: entity.trainingProgram,
      notes: entity.notes,
      subscriptionType: entity.subscriptionType,
      startDate: entity.startDate,
      endDate: entity.endDate,
      status: entity.status,
      initialPrice: entity.initialPrice,
      paymentMethod: entity.paymentMethod,
      entrySource: entity.entrySource,
      originalDateTime: entity.originalDateTime,
      subscriptionPrice: entity.subscriptionPrice,
      paymentDateTime: entity.paymentDateTime,
    );
  }
}
