import 'package:equatable/equatable.dart';

class Trainer extends Equatable {
  final int? id;
  final String name;
  final String? phone;
  final String? specialty;
  final double commissionRate;
  final String? notes;
  final String status;

  const Trainer({
    this.id,
    required this.name,
    this.phone,
    this.specialty,
    this.commissionRate = 0.0,
    this.notes,
    this.status = 'نشط',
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
      ];
}
