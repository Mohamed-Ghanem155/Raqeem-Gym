import 'package:equatable/equatable.dart';

class Trainer extends Equatable {
  final int? id;
  final String name;
  final String? phone;
  final String? specialty;
  final double commissionRate;
  final String? notes;
  final String status;
  final String? workingDays;
  final String? shiftStart;
  final String? shiftEnd;

  const Trainer({
    this.id,
    required this.name,
    this.phone,
    this.specialty,
    this.commissionRate = 0.0,
    this.notes,
    this.status = 'نشط',
    this.workingDays,
    this.shiftStart,
    this.shiftEnd,
  });

  @override
  List<Object?> get props => [
        id,
        name,
        phone,
        specialty,
        commissionRate,
        notes,
        status,
        workingDays,
        shiftStart,
        shiftEnd,
      ];
}
