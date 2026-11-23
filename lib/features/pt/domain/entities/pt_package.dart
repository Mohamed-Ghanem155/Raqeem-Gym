import 'package:equatable/equatable.dart';

class PtPackage extends Equatable {
  final int? id;
  final String name;
  final int sessionsCount;
  final double price;
  final int validityDays;
  final double trainerCommission;
  final bool isSingleSession;
  final String? notes;
  final String status;

  const PtPackage({
    this.id,
    required this.name,
    required this.sessionsCount,
    required this.price,
    this.validityDays = 30,
    this.trainerCommission = 0.0,
    this.isSingleSession = false,
    this.notes,
    this.status = 'نشط',
  });

  @override
  List<Object?> get props => [
        id,
        name,
        sessionsCount,
        price,
        validityDays,
        trainerCommission,
        isSingleSession,
        notes,
        status,
      ];
}
