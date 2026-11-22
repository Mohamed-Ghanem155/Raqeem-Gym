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
      ];
}
